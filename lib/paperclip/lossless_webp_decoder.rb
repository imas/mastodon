# frozen_string_literal: true

module Paperclip
  # LazyThumbnail saves WebP lossily, so lossless WebP attached to local posts is
  # turned back into PNG before it, and LosslessWebpConverter compresses it again.
  class LosslessWebpDecoder < Paperclip::Processor
    def make
      return @file unless options[:style] == :original && lossless_webp?

      dst = TempfileFactory.new.generate("#{File.basename(@file.path, '.*')}.png")
      Vips::Image.new_from_file(@file.path).autorot.pngsave(dst.path, compression: 1)

      attachment.instance_write(:content_type, 'image/png')
      attachment.instance_write(:file_name, "#{File.basename(attachment.instance_read(:file_name), '.*')}.png")

      dst
    rescue Vips::Error => e
      raise Paperclip::Error, "Error while decoding #{File.basename(@file.path)}: #{e}"
    end

    private

    # Lossless images have a `VP8L` chunk, while lossy ones have `VP8 `.
    def lossless_webp?
      return false unless attachment.instance_read(:content_type) == 'image/webp'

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
  end
end
