# frozen_string_literal: true

require "rails_helper"
require "base64"

RSpec.describe Micropost do
  subject(:micropost) { build(:micropost, user: user) }

  let(:user) { create(:user) }
  let(:jpeg) { File.binread(Rails.root.join("test/fixtures/files/kitten.jpg")) }
  let(:gif) { Base64.strict_decode64("R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7") }
  let(:png) do
    Base64.strict_decode64(
      "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL4sAAAAASUVORK5CYII="
    )
  end

  it "保存した投稿を投稿者とユーザーの投稿一覧から参照できる" do
    micropost.save!

    expect(micropost.reload.user).to eq(user)
    expect(user.microposts).to contain_exactly(micropost)
  end

  it "投稿者がいなければ無効になる" do
    micropost.user = nil

    expect(micropost).not_to be_valid
    expect(micropost.errors[:user_id]).not_to be_empty
  end

  it "空白だけの本文を拒否する" do
    micropost.content = "  "

    expect(micropost).not_to be_valid
    expect(micropost.errors.of_kind?(:content, :blank)).to be(true)
  end

  it "140文字を受け入れ、141文字を拒否する" do
    micropost.content = "あ" * 140
    expect(micropost).to be_valid

    micropost.content += "あ"
    expect(micropost).not_to be_valid
    expect(micropost.errors.of_kind?(:content, :too_long)).to be(true)
  end

  { jpeg: "jpg", gif: "gif", png: "png" }.each do |format, extension|
    it "#{format.upcase}画像を受け入れる" do
      micropost.image.attach(io: StringIO.new(public_send(format)), filename: "image.#{extension}")

      expect(micropost.image.blob.content_type).to eq("image/#{format}")
      expect(micropost).to be_valid
    end
  end

  it "テキストファイルを拒否する" do
    micropost.image.attach(io: StringIO.new("not an image"), filename: "image.txt")

    expect(micropost).not_to be_valid
    expect(micropost.errors[:image]).to include("must be a valid image format")
  end

  it "5 MB未満の画像を受け入れる" do
    micropost.image.attach(io: StringIO.new(jpeg.ljust(5.megabytes - 1, "\0")), filename: "image.jpg")

    expect(micropost.image.blob.byte_size).to eq(5.megabytes - 1)
    expect(micropost).to be_valid
  end

  it "ちょうど5 MBの画像を拒否する" do
    micropost.image.attach(io: StringIO.new(jpeg.ljust(5.megabytes, "\0")), filename: "image.jpg")

    expect(micropost.image.blob.byte_size).to eq(5.megabytes)
    expect(micropost).not_to be_valid
    expect(micropost.errors[:image]).to include("should be less than 5MB")
  end
end
