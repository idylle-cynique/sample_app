# frozen_string_literal: true

require "rails_helper"

RSpec.describe "パスワード再設定" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, activated: true) }
  let(:new_password) { "new password" }
  let(:valid_password_params) { { password: new_password, password_confirmation: new_password } }

  around do |example|
    travel_to(Time.zone.local(2026, 1, 10, 12)) { example.run }
  end

  describe "再設定リクエスト" do
    it "登録済みのアドレスにURLを送り、トークンのダイジェストと送信時刻を保存する" do
      expect do
        post password_resets_path, params: { password_reset: { email: user.email.upcase } }
      end.to change { ActionMailer::Base.deliveries.size }.by(1)

      expect(response).to redirect_to(root_path)
      mail = ActionMailer::Base.deliveries.last
      link = delivered_mail_link(mail, "Reset password")
      token = link.path.split("/").fetch(2)
      expect(mail.to).to eq([user.email])
      expect(mail.subject).to eq("Password reset")
      expect(mail.text_part.decoded).to include(link.to_s)
      expect(link.request_uri).to eq(edit_password_reset_path(token, email: user.email))
      expect(user.reload.reset_digest).to be_present
      expect(user.reset_digest).not_to eq(token)
      expect(user.authenticated?(:reset, token)).to be(true)
      expect(user.reset_sent_at).to eq(Time.current)
    end

    it "未登録のアドレスには送信せず、既存ユーザーの認証情報も変更しない" do
      user.create_reset_digest

      expect do
        post password_resets_path, params: { password_reset: { email: "unknown@example.com" } }
      end.not_to(change { [ActionMailer::Base.deliveries.size, user.reload.attributes] })

      expect(response).to have_http_status(422)
      expect(response.parsed_body.at_css(".alert-danger").text).to include("Email address not found")
    end
  end

  describe "メール内のリンク" do
    let(:link) { delivered_mail_link(ActionMailer::Base.deliveries.last, "Reset password") }
    let(:token) { link.path.split("/").fetch(2) }
    let(:attempted_token) { token }
    let(:attempted_email) { user.email }
    let(:destination) { root_path }
    let(:affected_users) { [user] }

    before do
      post password_resets_path, params: { password_reset: { email: user.email } }
    end

    { "2時間の1秒前" => 2.hours - 1.second, "ちょうど2時間後" => 2.hours }.each do |description, elapsed|
      it "送信から#{description}のリンクを表示し、更新を受け付ける" do
        travel elapsed

        get link.request_uri

        expect(response).to have_http_status(:ok)
        form = response.parsed_body.at_css("form[action='#{password_reset_path(token)}']")
        expect(form.at_css("input[type=hidden][name=email]")["value"]).to eq(user.email)
        expect(form.css("input[type=password]").map { |field| field["name"] }).to contain_exactly(
          "user[password]", "user[password_confirmation]"
        )

        expect do
          patch password_reset_path(token), params: { email: user.email, user: valid_password_params }
        end.to(change { user.reload.password_digest })
        expect(response).to redirect_to(user_path(user))
      end
    end

    it "パスワードを更新し、以前のパスワードと再設定トークンを失効させてログインする" do
      old_password = user.password
      patch password_reset_path(token), params: { email: user.email, user: valid_password_params }

      expect(response).to redirect_to(user_path(user))
      expect(user.reload.authenticate(new_password)).to eq(user)
      expect(user.authenticate(old_password)).to be(false)
      expect(user.reset_digest).to be_nil
      get edit_user_path(user)
      expect(response).to have_http_status(:ok)
    end

    shared_examples "再設定リンクの拒否" do
      it "表示と更新を拒否し、認証情報とゲスト状態を維持する" do
        expect do
          get edit_password_reset_path(attempted_token, email: attempted_email)
        end.not_to(change { affected_users.map { |member| member.reload.attributes } })
        expect(response).to redirect_to(destination)

        expect do
          patch password_reset_path(attempted_token), params: { email: attempted_email, user: valid_password_params }
        end.not_to(change { affected_users.map { |member| member.reload.attributes } })
        expect(response).to redirect_to(destination)

        get users_path
        expect(response).to redirect_to(login_path)
      end
    end

    context "送信から2時間1秒後の場合" do
      let(:destination) { new_password_reset_path }

      before { travel 2.hours + 1.second }

      include_examples "再設定リンクの拒否"
    end

    context "トークンが不正な場合" do
      let(:attempted_token) { "invalid-token" }

      include_examples "再設定リンクの拒否"
    end

    context "別の登録済みメールアドレスを指定した場合" do
      let(:other) { create(:user, activated: true) }
      let(:attempted_email) { other.email }
      let(:affected_users) { [user, other] }

      before { other.create_reset_digest }

      include_examples "再設定リンクの拒否"
    end

    context "ユーザーが未有効化の場合" do
      let(:user) { create(:user) }

      include_examples "再設定リンクの拒否"
    end

    context "トークンが使用済みの場合" do
      before do
        patch password_reset_path(token), params: { email: user.email, user: valid_password_params }
        expect(response).to redirect_to(user_path(user))
        delete logout_path
      end

      include_examples "再設定リンクの拒否"
    end

    {
      "空のパスワード" => ["", ""],
      "短すぎるパスワード" => %w[short short],
      "確認値が一致しないパスワード" => ["new password", "different password"]
    }.each do |description, (password, confirmation)|
      it "#{description}ではエラーを表示し、既存の認証情報を維持する" do
        expect do
          patch password_reset_path(token), params: {
            email: user.email, user: { password: password, password_confirmation: confirmation }
          }
        end.not_to(change { user.reload.slice(:password_digest, :reset_digest, :reset_sent_at) })

        expect(response).to have_http_status(422)
        expect(response.parsed_body.css("#error_explanation li")).not_to be_empty
        expect(user.authenticate(user.password)).to eq(user)
        get users_path
        expect(response).to redirect_to(login_path)
      end
    end
  end
end
