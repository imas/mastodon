# frozen_string_literal: true

module Paperclip
  # Saves PNG and lossless WebP files attached to posts as WebP.
  # LazyThumbnail would save WebP at a low quality, and converting its output would
  # write an extra PNG, so this encodes the image directly after resizing it.
  class WebpConverter < Paperclip::LazyThumbnail
    # Lossless wins on flat illustrations and text, where lossy artifacts are also easy to notice.
    # Effort 0 can make flat illustrations several times larger than the PNG.
    LOSSLESS_OPTIONS = { lossless: true, effort: 1 }.freeze

    # Without smart subsampling, thin red lines look dull.
    LOSSY_OPTIONS = { Q: 90, smart_subsample: true }.freeze

    # Lossless takes far more time and memory, and never won above these sizes in our measurements.
    LOSSLESS_MAX_BYTES_PER_PIXEL = { 'image/png' => 0.5, 'image/webp' => 0.2 }.freeze

    # The WebP format cannot store a longer side than this.
    MAX_SIDE = 16_383

    # Remote files are converted in Sidekiq, which has little memory to spare.
    REMOTE_MAX_PIXELS = 1920 * 1080

    # Encoding a 4K image takes over 200MB, so images are converted one at a time.
    LOCK = Mutex.new

    def make
      return super unless convertible?

      @image = transformed_image
      return super if too_large?

      converted = LOCK.synchronize { smallest_webp }

      # WebP files have to be kept even if they get larger, because LazyThumbnail would save them lossily.
      if png? && converted.size >= @file.size
        converted.close(true)
        return super
      end

      attachment.instance_write(:content_type, 'image/webp')
      attachment.instance_write(:file_name, "#{File.basename(attachment.instance_read(:file_name), '.*')}.webp")

      converted
    rescue Vips::Error => e
      raise Paperclip::Error, "Error while converting #{@basename} to WebP: #{e}"
    end

    private

    def convertible?
      return false unless options[:style] == :original

      png? ? !animated_remote_png? : lossless_webp?
    end

    def content_type
      @content_type ||= attachment.instance_read(:content_type)
    end

    def png?
      content_type == 'image/png'
    end

    # Lossless images have a `VP8L` chunk, while lossy ones have `VP8 `.
    def lossless_webp?
      return false unless content_type == 'image/webp'

      File.open(@file.path, 'rb') do |io|
        io.seek(12) # `RIFF`, file size and `WEBP`

        while (header = io.read(8)) && header.bytesize == 8
          type, size = header.unpack('a4V')

          return true if type == 'VP8L'
          return false if ['VP8 ', 'ANMF'].include?(type)

          io.seek(size + (size % 2), IO::SEEK_CUR)
        end
      end

      false
    end

    # Animated PNG files attached to local posts have always been saved as a still image.
    def animated_remote_png?
      return false if attachment.instance.local?

      frames = animation_frames
      Rails.logger.info("Animated PNG not converted to WebP: frames=#{frames} bytes=#{@file.size}") if frames
      frames.present?
    end

    def animation_frames
      File.open(@file.path, 'rb') do |io|
        io.seek(8) # PNG signature

        while (header = io.read(8)) && header.bytesize == 8
          size, type = header.unpack('Na4')

          return io.read(4)&.unpack1('N') if type == 'acTL'
          break if type == 'IDAT'

          io.seek(size + 4, IO::SEEK_CUR) # data and CRC
        end
      end
    end

    def too_large?
      return true if [@image.width, @image.height].max > MAX_SIDE

      !attachment.instance.local? && @image.width * @image.height > REMOTE_MAX_PIXELS
    end

    def smallest_webp
      return encode(@image, LOSSY_OPTIONS) if bytes_per_pixel > LOSSLESS_MAX_BYTES_PER_PIXEL[content_type]

      # The image is read sequentially, so it has to be in memory to be encoded twice.
      image = @image.copy_memory
      smallest, largest = [LOSSLESS_OPTIONS, LOSSY_OPTIONS].map { |save_options| encode(image, save_options) }.sort_by(&:size)
      largest.close(true)
      smallest
    end

    def bytes_per_pixel
      @file.size.to_f / (@current_geometry.width * @current_geometry.height)
    end

    def encode(image, save_options)
      TempfileFactory.new.generate("#{@basename}.webp").tap do |dst|
        image.webpsave(dst.path, **save_options)
      end
    end
  end
end
