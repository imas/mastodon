# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MediaAttachment, :attachment_processing do
  describe '投稿に添付された PNG を WebP にして保存する' do
    context '不透過の PNG を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: attachment_fixture('photo.png')) }

      it 'WebP として保存する' do
        expect(media)
          .to have_attributes(
            type: eq('image'),
            file_content_type: eq('image/webp'),
            file_file_name: end_with('.webp'),
            file_file_size: eq(File.size(media.file.path(:original)))
          )
        expect(FastImage.type(media.file.path(:original))).to eq :webp
      end

      it '縮小版も WebP になる' do
        expect(media.file.path(:small)).to end_with('.webp')
        expect(FastImage.type(media.file.path(:small))).to eq :webp
      end
    end

    context '写真のように色数の多い PNG を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: attachment_fixture('photo.png')) }

      it '非可逆 WebP として保存する' do
        expect(media.file_content_type).to eq 'image/webp'
        expect(File.binread(media.file.path(:original))).to_not include('VP8L')
      end

      it '時間とメモリのかかる可逆 WebP は試さない' do
        allow(Vips::Operation).to receive(:call).and_call_original
        media

        expect(Vips::Operation).to_not have_received(:call).with('webpsave', anything, hash_including(lossless: true), any_args)
      end
    end

    context '塗りの多い PNG を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: attachment_fixture('not-transparent.png')) }

      it '小さくなる可逆 WebP として保存し、画素を変えない' do
        original = Vips::Image.new_from_file(attachment_fixture('not-transparent.png').path)
        saved = Vips::Image.new_from_file(media.file.path(:original))

        expect(File.binread(media.file.path(:original))).to include('VP8L')
        expect((saved.extract_band(0, n: 3) - original.extract_band(0, n: 3)).abs.max).to eq 0
      end
    end

    context '背景と色差の大きい細い線を含む PNG を添付したとき' do
      let(:line) { [40, 40, 500, 1] }
      let(:source) { noisy_png_with_red_line(line) }
      let(:media) { Fabricate(:media_attachment, file: source) }

      it '線の色がくすまない' do
        saved = Vips::Image.new_from_file(media.file.path(:original))
        original = Vips::Image.new_from_file(source.path)

        expect(File.binread(media.file.path(:original))).to_not include('VP8L')
        expect(saved.crop(*line).extract_band(0).avg).to be_within(40).of(original.crop(*line).extract_band(0).avg)
      end

      it '縮小版でも線の色がくすまない' do
        saved = Vips::Image.new_from_file(media.file.path(:small))
        # What the thumbnail looks like before it is encoded
        expected = Vips::Image.thumbnail(source.path, saved.width, height: saved.height)

        expect(reddest_row(saved)).to be_within(25).of(reddest_row(expected))
      end
    end

    context '透過 PNG を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: attachment_fixture('transparent.png')) }

      it '透過を保ったまま WebP として保存する' do
        original = Vips::Image.new_from_file(attachment_fixture('transparent.png').path)
        saved = Vips::Image.new_from_file(media.file.path(:original))

        expect(media.file_content_type).to eq 'image/webp'
        expect((saved.extract_band(3) - original.extract_band(3)).abs.max).to eq 0
      end
    end

    context 'JPEG を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: attachment_fixture('attachment.jpg')) }

      it 'JPEG のまま保存する' do
        expect(media.file_content_type).to eq 'image/jpeg'
        expect(FastImage.type(media.file.path(:original))).to eq :jpeg
      end
    end

    context 'WebUI が変換した可逆 WebP を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: lossless_webp('photo.png')) }
      let(:media_from_png) { Fabricate(:media_attachment, file: attachment_fixture('photo.png')) }

      it '本家の低い品質では保存し直さず、PNG と同じ基準で圧縮する' do
        expect(media).to have_attributes(file_content_type: 'image/webp', file_file_name: end_with('.webp'))
        expect(media.file_file_size).to be_within(100).of(media_from_png.file_file_size)
      end
    end

    context '非可逆 WebP を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: attachment_fixture('600x400.webp')) }

      it '可逆 WebP にはしない' do
        expect(media.file_content_type).to eq 'image/webp'
        expect(File.binread(media.file.path(:original))).to_not include('VP8L')
      end
    end

    context '画素数の上限を超える PNG を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: generated_png(4000, 3000)) }

      it '上限まで縮小してから WebP として保存する' do
        width, height = FastImage.size(media.file.path(:original))

        expect(media.file_content_type).to eq 'image/webp'
        expect(width * height).to be_within(10_000).of(described_class::IMAGE_STYLES[:original][:pixels])
      end
    end

    context 'リモートの投稿に PNG が添付されているとき' do
      let(:media) { remote_media(attachment_fixture('photo.png').read) }

      it 'WebP として保存する' do
        expect(media).to have_attributes(file_content_type: 'image/webp', file_file_name: end_with('.webp'))
        expect(FastImage.type(media.file.path(:original))).to eq :webp
        expect(FastImage.type(media.file.path(:small))).to eq :webp
      end
    end

    context 'リモートの投稿に FullHD より大きい PNG が添付されているとき' do
      let(:media) { remote_media(generated_png(1921, 1080).read) }

      it '変換せず PNG のまま保存する' do
        expect(media.file_content_type).to eq 'image/png'
        expect(FastImage.type(media.file.path(:original))).to eq :png
      end
    end

    context 'リモートの投稿にアニメーション PNG が添付されているとき' do
      let(:body) do
        # An animated PNG has an `acTL` chunk between `IHDR`, which ends at byte 33, and `IDAT`
        control = "acTL#{[1, 0].pack('N2')}"
        attachment_fixture('photo.png').read.b.insert(33, [8].pack('N') + control + [Zlib.crc32(control)].pack('N'))
      end
      let(:media) { remote_media(body) }

      it '動きを失わないよう PNG のまま保存する' do
        expect(media.file_content_type).to eq 'image/png'
        expect(File.binread(media.file.path(:original))).to eq body
      end

      it '変換を検討できるよう、コマ数とサイズをログに残す' do
        allow(Rails.logger).to receive(:info).and_call_original
        media

        expect(Rails.logger).to have_received(:info).with("Animated PNG not converted to WebP: frames=1 bytes=#{body.bytesize}").once
      end
    end

    context 'WebP にすると大きくなる PNG を添付したとき' do
      it '小さい PNG のほうを残す' do
        file = attachment_fixture('photo.png')
        attachment = instance_double(Paperclip::Attachment, instance: described_class.new, instance_read: 'image/png', instance_write: nil)
        allow(attachment).to receive(:instance_read).with(:file_name).and_return('photo.png')
        converter = Paperclip::WebpConverter.new(file, described_class::IMAGE_STYLES[:original].merge(style: :original), attachment)
        # Which images get larger depends on the version of libvips
        larger = Tempfile.new(['larger', '.webp']).tap { |webp| webp.write('0' * (file.size + 1)) && webp.flush }
        allow(converter).to receive(:encode).and_return(larger)

        expect(File.extname(converter.make.path)).to eq '.png'
        expect(attachment).to_not have_received(:instance_write)
      end
    end

    context '一辺が WebP の上限を超える PNG を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: generated_png(16_384, 100)) }

      it 'PNG のまま保存する' do
        expect(media).to have_attributes(file_content_type: 'image/png', file_file_name: end_with('.png'))
        expect(FastImage.size(media.file.path(:original))).to eq [16_384, 100]
      end
    end
  end

  describe '変換にかかる時間を抑える' do
    before { allow(Vips::Operation).to receive(:call).and_call_original }

    def have_written_png
      have_received(:call).with(match(/pngsave|SavePng/i), any_args)
    end

    context 'PNG を添付したとき' do
      it '途中の PNG を書き出さない' do
        Fabricate(:media_attachment, file: attachment_fixture('photo.png'))

        expect(Vips::Operation).to_not have_written_png
      end
    end

    context 'WebUI が変換した可逆 WebP を添付したとき' do
      it '途中の PNG を書き出さない' do
        Fabricate(:media_attachment, file: lossless_webp('photo.png'))

        expect(Vips::Operation).to_not have_written_png
      end
    end
  end

  describe '変換中のメモリ使用量を抑える' do
    context '複数の PNG が同時に添付されたとき' do
      it '1 枚ずつ変換する' do
        file = attachment_fixture('photo.png')
        attachment = instance_double(Paperclip::Attachment, instance: described_class.new, instance_read: 'image/png', instance_write: nil)
        converter = Paperclip::WebpConverter.new(file, described_class::IMAGE_STYLES[:original].merge(style: :original), attachment)

        thread = Paperclip::WebpConverter::LOCK.synchronize do
          Thread.new { converter.make }.tap { |waiting| expect(waiting.join(1)).to be_nil }
        end

        expect(File.extname(thread.value.path)).to eq '.webp'
      end
    end
  end

  # The processors depend on `remote_url`, so it has to be set before the file as in production.
  def remote_media(body)
    stub_request(:get, 'https://example.com/photo.png')
      .to_return(status: 200, headers: { 'Content-Type' => 'image/png' }, body: body)

    described_class.create!(account: Fabricate(:account), remote_url: 'https://example.com/photo.png').tap do |media|
      media.download_file!
      media.save!
    end
  end

  def lossless_webp(fixture)
    file = Tempfile.new(['lossless', '.webp'])
    Vips::Image.new_from_file(attachment_fixture(fixture).path).webpsave(file.path, lossless: true)
    file
  end

  def noisy_png_with_red_line(line)
    file = Tempfile.new(['line', '.png'])
    noise = Vips::Image.gaussnoise(600, 400, mean: 0, sigma: 8, seed: 1)
    left, top, width, height = line
    image = (noise.bandjoin([noise, noise]) + [20, 30, 120]).cast(:uchar).copy(interpretation: :srgb)
    image.draw_rect([255, 0, 40], left, top, width, height, fill: true).pngsave(file.path)
    file
  end

  def reddest_row(image)
    image.crop(60, 0, 400, image.height).extract_band(0).project[1].max / 400.0
  end

  def generated_png(width, height)
    file = Tempfile.new(['generated', '.png'])
    Vips::Image.black(width, height, bands: 3).copy(interpretation: :srgb).pngsave(file.path)
    file
  end
end
