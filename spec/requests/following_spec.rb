# frozen_string_literal: true

require "rails_helper"

RSpec.describe "フォローとフォロー一覧" do
  let(:user) { create(:user, activated: true) }
  let(:other) { create(:user, activated: true) }

  context "ログイン済みの場合" do
    let(:stream) { Nokogiri::HTML.fragment(response.body) }
    let(:stream_form) { stream.at_css("turbo-stream[action=update][target=follow_form] template form") }
    let(:stream_count) { stream.at_css("turbo-stream[action=update][target=followers] template").text.strip }

    before { sign_in(user) }

    it "HTMLでフォローし、相手のプロフィールへ遷移する" do
      expect do
        post relationships_path, params: { followed_id: other.id }
      end.to change(user.active_relationships, :count).by(1)

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(user_path(other))
      expect(user.reload.following).to contain_exactly(other)
      expect(other.reload.followers).to contain_exactly(user)
    end

    it "HTMLでフォロー解除し、相手のプロフィールへ遷移する" do
      relationship = Relationship.create!(follower: user, followed: other)

      expect do
        delete relationship_path(relationship)
      end.to change(user.active_relationships, :count).by(-1)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(user_path(other))
      expect(user.reload.following).to be_empty
      expect(other.reload.followers).to be_empty
    end

    it "Turbo Streamでフォローし、ボタンとフォロワー件数を更新する" do
      expect do
        post relationships_path(format: :turbo_stream), params: { followed_id: other.id }
      end.to change(user.active_relationships, :count).by(1)

      relationship = user.active_relationships.find_by!(followed: other)
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(stream_form["action"]).to eq(relationship_path(relationship))
      expect(stream_form.at_css("input[type=submit]")["value"]).to eq("Unfollow")
      expect(stream_count).to eq("1")
      expect(other.reload.followers).to contain_exactly(user)
    end

    it "Turbo Streamでフォロー解除し、ボタンとフォロワー件数を更新する" do
      relationship = Relationship.create!(follower: user, followed: other)

      expect do
        delete relationship_path(relationship, format: :turbo_stream)
      end.to change(user.active_relationships, :count).by(-1)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(stream_form["action"]).to eq(relationships_path)
      expect(stream_form.at_css("input[type=submit]")["value"]).to eq("Follow")
      expect(stream_count).to eq("0")
      expect(other.reload.followers).to be_empty
    end

    it "FollowingとFollowersで関係の向きに応じた一覧と件数を表示する" do
      incoming = create_list(:user, 2, activated: true)
      create(:user, activated: true)
      user.follow(other)
      incoming.each { |follower| follower.follow(user) }

      {
        "Following" => [following_user_path(user), [other]],
        "Followers" => [followers_user_path(user), incoming]
      }.each do |title, (path, members)|
        get path

        expect(response).to have_http_status(422)
        expect(response.parsed_body.at_css("h3").text).to eq(title)
        expect(response.parsed_body.at_css("##{title.downcase}").text.strip).to eq(members.size.to_s)
        links = response.parsed_body.css("ul.users.follow > li > a")
        expect(links.map { |link| [link.text, link["href"]] }).to match_array(
          members.map { |member| [member.name, user_path(member)] }
        )
      end
    end
  end

  context "ゲストの場合" do
    it "フォローを拒否し、ログインへ誘導する" do
      expect do
        post relationships_path, params: { followed_id: other.id }
      end.not_to change(Relationship, :count)

      expect_login_redirect
    end

    it "フォロー解除を拒否し、ログインへ誘導する" do
      relationship = Relationship.create!(follower: user, followed: other)

      expect { delete relationship_path(relationship) }.not_to change(Relationship, :count)
      expect_login_redirect
      expect(relationship.reload.follower).to eq(user)
    end

    it "FollowingとFollowersの両一覧からログインへ誘導する" do
      [following_user_path(user), followers_user_path(user)].each do |path|
        get path
        expect_login_redirect
      end
    end
  end

  private

  # 認証が必要な操作が303でログインへ遷移することを確認する。
  def expect_login_redirect
    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to(login_path)
  end
end
