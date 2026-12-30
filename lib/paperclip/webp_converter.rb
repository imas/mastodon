# frozen_string_literal: true

module Paperclip
  # Converts PNG files attached to posts to WebP.
  # It must run after LazyThumbnail, which resizes the image and strips its metadata.
  class WebpConverter < Paperclip::Processor
    # Lossless wins on flat illustrations and text, where lossy artifacts are also easy to notice.
    # Effort 0 can make flat illustrations several times larger than the PNG.
    LOSSLESS_OPTIONS = { lossless: true, effort: 1 }.freeze

    # Without smart subsampling, thin red lines look dull.
    LOSSY_OPTIONS = { Q: 90, smart_subsample: true }.freeze

    # Lossless takes far more time and memory, and never won above this PNG size in our measurements.
    LOSSLESS_MAX_BYTES_PER_PIXEL = 0.5

    # The WebP format cannot store a longer side than this.
    MAX_SIDE = 16_383

    # Remote files are converted in Sidekiq, which has little memory to spare.
    REMOTE_MAX_PIXELS = 1920 * 1080

    # Encoding a 4K image takes over 200MB, so images are converted one at a time.
    LOCK = Mutex.new

    def make
      return @file unless options[:style] == :original && attachment.instance_read(:content_type) == 'image/png'

      if (frames = animation_frames)
        Rails.logger.info("Animated PNG not converted to WebP: frames=#{frames} bytes=#{@file.size}")
        return @file
      end

      @image = Vips::Image.new_from_file(@file.path)
      return @file if too_large?

      candidates = LOCK.synchronize { candidate_options.map { |save_options| encode(save_options) } }
      smallest = [@file, *candidates].min_by(&:size)
      candidates.each { |candidate| candidate.close(true) unless candidate == smallest }

      if smallest != @file
        attachment.instance_write(:content_type, 'image/webp')
        attachment.instance_write(:file_name, "#{File.basename(attachment.instance_read(:file_name), '.*')}.webp")
      end

      smallest
    rescue Vips::Error => e
      raise Paperclip::Error, "Error while converting #{File.basename(@file.path)} to WebP: #{e}"
    end

    private

    # LazyThumbnail leaves small remote files as they are, so they can still be animated.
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

    def candidate_options
      bytes_per_pixel = @file.size.to_f / (@image.width * @image.height)

      bytes_per_pixel > LOSSLESS_MAX_BYTES_PER_PIXEL ? [LOSSY_OPTIONS] : [LOSSLESS_OPTIONS, LOSSY_OPTIONS]
    end

    def encode(save_options)
      TempfileFactory.new.generate("#{File.basename(@file.path, '.*')}.webp").tap do |dst|
        @image.webpsave(dst.path, **save_options)
      end
    end
  end
end
