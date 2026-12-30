# frozen_string_literal: true

module Paperclip
  # Converts PNG files attached to local posts to lossless WebP.
  # It must run after LazyThumbnail, which resizes the image and strips its metadata.
  class LosslessWebpConverter < Paperclip::Processor
    # Effort 0 can make flat illustrations several times larger than the PNG.
    EFFORT = 1

    # The WebP format cannot store a longer side than this.
    MAX_SIDE = 16_383

    # Encoding a 4K image takes over 200MB, so images are converted one at a time.
    LOCK = Mutex.new

    def make
      return @file unless options[:style] == :original && attachment.instance_read(:content_type) == 'image/png'

      image = Vips::Image.new_from_file(@file.path)
      return @file if [image.width, image.height].max > MAX_SIDE

      dst = TempfileFactory.new.generate("#{File.basename(@file.path, '.*')}.webp")
      LOCK.synchronize { image.webpsave(dst.path, lossless: true, effort: EFFORT) }

      if dst.size >= @file.size
        dst.close(true)
        return @file
      end

      attachment.instance_write(:content_type, 'image/webp')
      attachment.instance_write(:file_name, "#{File.basename(attachment.instance_read(:file_name), '.*')}.webp")

      dst
    rescue Vips::Error => e
      raise Paperclip::Error, "Error while converting #{File.basename(@file.path)} to WebP: #{e}"
    end
  end
end
