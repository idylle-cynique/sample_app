# frozen_string_literal: true

require "rails_helper"

RSpec.describe "アカウント有効化" do
  let(:attributes) { attributes_for(:user) }
  let(:user) { User.find_by!(email: attributes.fetch(:email)) }

  before do
    expect do
      post users_path, params: { user: attributes }
    end.to change { ActionMailer::Base.deliveries.size }.by(1)
  end

  let(:mail) { ActionMailer::Base.deliveries.last }
  let(:link) { delivered_mail_link(mail, "Activate") }
  let(:token) { link.path.split("/").fetch(2) }

  it "登録メールにユーザー名と有効化URLを掲載し、保存済みダイジェストと照合できる" do
    expect(mail.to).to eq([user.email])
    expect(mail.subject).to eq("Account activation")
    expect(mail.html_part.decoded).to include(user.name)
    expect(mail.text_part.decoded).to include(user.name, link.to_s)
    expect(link.request_uri).to eq(edit_account_activation_path(token, email: user.email))
    expect(user.activation_digest).to be_present
    expect(user.activation_digest).not_to eq(token)
    expect(user.authenticated?(:activation, token)).to be(true)
    expect(user).not_to be_activated
  end

  it "メール内のURLでアカウントを有効化し、そのユーザーとしてログインする" do
    get link.request_uri

    expect(response).to redirect_to(user_path(user))
    expect(user.reload).to be_activated
    expect(user.activated_at).to be_present

    get edit_user_path(user)
    expect(response).to have_http_status(:ok)
  end

  it "トークンが違うリンクを拒否する" do
    expect_activation_rejected(edit_account_activation_path("invalid-token", email: user.email), user)
    expect(user.reload).not_to be_activated
  end

  it "未登録のメールアドレスでの有効化を拒否する" do
    expect_activation_rejected(edit_account_activation_path(token, email: "unknown@example.com"), user)
    expect(user.reload).not_to be_activated
  end

  it "トークンと別の登録済みメールアドレスの組み合わせを拒否する" do
    other = create(:user)

    expect_activation_rejected(edit_account_activation_path(token, email: other.email), user, other)
    expect(user.reload).not_to be_activated
    expect(other.reload).not_to be_activated
  end

  it "ログアウト後に使用済みリンクを開いてもログインできない" do
    get link.request_uri
    expect(response).to redirect_to(user_path(user))
    delete logout_path
    expect(user.reload).to be_activated

    expect_activation_rejected(link.request_uri, user)
  end

  private

  # リンクを開き、有効化状態とセッションが変更されないことを確認する。
  def expect_activation_rejected(path, *users)
    expect { get path }.not_to(change { activation_states(users) })
    expect(response).to redirect_to(root_path)
    get users_path
    expect(response).to redirect_to(login_path)
  end

  # 有効化状態と記録時刻をDBから取得する。
  def activation_states(users)
    users.map { |member| member.reload.slice(:activated, :activated_at) }
  end
end
