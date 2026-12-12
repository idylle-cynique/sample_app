# frozen_string_literal: true

require "rails_helper"

RSpec.describe "マイクロポスト" do
  let(:user) { create(:user, activated: true) }

  describe "POST /microposts" do
    context "ログイン済みの場合" do
      before { sign_in(user) }

      it "本文を現在のユーザーの投稿として保存し、フィードに表示する" do
        expect do
          post microposts_path, params: { micropost: { content: "New post" } }
        end.to change(user.microposts, :count).by(1)

        expect(response).to redirect_to(root_path)
        micropost = user.microposts.find_by!(content: "New post")
        follow_redirect!
        expect(response.parsed_body.at_css("#micropost-#{micropost.id} .content").text.strip).to eq("New post")
      end

      it "JPEGを添付して保存し、フィードに画像を表示する" do
        image = fixture_file_upload(Rails.root.join("test/fixtures/files/kitten.jpg"), "image/jpeg")

        expect do
          post microposts_path, params: { micropost: { content: "Post with image", image: image } }
        end.to change(user.microposts, :count).by(1).and change(ActiveStorage::Attachment, :count).by(1)

        expect(response).to redirect_to(root_path)
        micropost = user.microposts.find_by!(content: "Post with image")
        blob = micropost.image.blob
        expect(blob.filename.to_s).to eq("kitten.jpg")
        expect(blob.download).to eq(File.binread(image.path))
        follow_redirect!
        expect(response.parsed_body.at_css("#micropost-#{micropost.id} .content img")["src"]).to be_present
      ensure
        blob&.delete
      end

      { "空の本文" => "", "141文字の本文" => "あ" * 141 }.each do |description, content|
        it "#{description}では投稿を保存せずエラーを返す" do
          expect_rejected_post(content: content)
        end
      end

      it "対応外の画像形式では投稿も添付も保存しない" do
        image = Rack::Test::UploadedFile.new(StringIO.new("plain text"), "text/plain", original_filename: "image.txt")

        expect_rejected_post(content: "Post with an unsupported image", image: image)
        expect(response.parsed_body.at_css("#error_explanation").text).to include("must be a valid image format")
      end

      it "5 MBの画像では投稿も添付も保存しない" do
        jpeg = File.binread(Rails.root.join("test/fixtures/files/kitten.jpg")).ljust(5.megabytes, "\0")
        image = Rack::Test::UploadedFile.new(StringIO.new(jpeg), "image/jpeg", true, original_filename: "image.jpg")

        expect_rejected_post(content: "Post with a large image", image: image)
        expect(response.parsed_body.at_css("#error_explanation").text).to include("should be less than 5MB")
      end
    end

    it "ゲストをログインへ誘導し、投稿を保存しない" do
      expect do
        post microposts_path, params: { micropost: { content: "Guest post" } }
      end.not_to change(Micropost, :count)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(login_path)
    end
  end

  describe "DELETE /microposts/:id" do
    let!(:micropost) { create(:micropost, user: user) }

    it "投稿者本人が削除できる" do
      sign_in(user)

      expect { delete micropost_path(micropost) }.to change(Micropost, :count).by(-1)
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(root_path)
      expect(Micropost.exists?(micropost.id)).to be(false)

      follow_redirect!
      expect(response.parsed_body.at_css("#micropost-#{micropost.id}")).to be_nil
    end

    it "他のユーザーには削除リンクを表示せず、直接の削除要求も拒否する" do
      sign_in(create(:user, activated: true))
      get user_path(user)

      row = response.parsed_body.at_css("#micropost-#{micropost.id}")
      expect(row.at_css("a[data-turbo-method=delete]")).to be_nil
      expect { delete micropost_path(micropost) }.not_to change(Micropost, :count)
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(root_path)
      expect(micropost.reload.user).to eq(user)
    end

    it "ゲストをログインへ誘導し、投稿を削除しない" do
      expect { delete micropost_path(micropost) }.not_to change(Micropost, :count)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(login_path)
      expect(micropost.reload.user).to eq(user)
    end
  end

  describe "投稿の表示" do
    it "プロフィールを新着順に分割し、次ページに重複や欠落がない" do
      posts = Array.new(Micropost.per_page + 1) do |index|
        create(:micropost, user: user, created_at: Time.current - index.minutes)
      end
      create(:micropost)

      get user_path(user)

      expect(response).to have_http_status(:ok)
      expect(rendered_post_ids).to eq(posts.first(Micropost.per_page).map(&:id))
      next_link = response.parsed_body.at_css(".pagination a[rel=next]")
      expect(next_link).to be_present

      get next_link["href"]

      expect(response).to have_http_status(:ok)
      expect(rendered_post_ids).to eq([posts.last.id])
      expect(response.parsed_body.at_css(".pagination a[rel=next]")).to be_nil
    end

    it "ログインユーザーのフィードには本人とフォロー相手の投稿だけを新着順に表示する" do
      followed = create(:user, activated: true)
      user.follow(followed)
      own = create(:micropost, user: user, created_at: 3.days.ago)
      followed_post = create(:micropost, user: followed, created_at: 2.days.ago)
      latest = create(:micropost, user: user, created_at: 1.day.ago)
      create(:micropost, created_at: 1.hour.ago)
      sign_in(user)

      get root_path

      expect(response).to have_http_status(:ok)
      expect(rendered_post_ids).to eq([latest.id, followed_post.id, own.id])
    end
  end

  private

  # 無効な投稿で投稿・添付・Blobが増えず、入力エラーが表示されることを確認する。
  def expect_rejected_post(attributes)
    expect do
      post microposts_path, params: { micropost: attributes }
    end.not_to(change { persisted_post_counts })

    expect(response).to have_http_status(422)
    expect(response.parsed_body.css("#error_explanation li")).not_to be_empty
  end

  # 投稿と添付ファイルの保存件数を返す。
  def persisted_post_counts
    [Micropost.count, ActiveStorage::Attachment.count, ActiveStorage::Blob.count]
  end

  # 投稿一覧に出力されたIDを表示順で返す。
  def rendered_post_ids
    response.parsed_body.css("ol.microposts > li").map { |row| row["id"].delete_prefix("micropost-").to_i }
  end
end
