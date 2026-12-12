# frozen_string_literal: true

require "rails_helper"

RSpec.describe "ブラウザーでのユーザー登録" do
  it "入力を訂正して登録し、メール内のリンクを開いてからログインする" do
    user_count = User.count
    delivery_count = ActionMailer::Base.deliveries.size
    visit signup_path
    click_button "Create my account"

    expect(page).to have_css("#error_explanation")
    expect(User.count).to eq(user_count)

    fill_in "user_name", with: "New User"
    fill_in "user_email", with: "new@example.com"
    fill_in "user_password", with: "valid password"
    fill_in "user_password_confirmation", with: "valid password"
    click_button "Create my account"

    expect(page).to have_current_path(root_path)
    expect(page).to have_css(".alert-info", text: "activate your account")
    expect(page).to have_link("Log in", href: login_path)
    expect(User.find_by!(email: "new@example.com")).not_to be_activated

    expect(ActionMailer::Base.deliveries.size).to eq(delivery_count + 1)
    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq(["new@example.com"])
    visit delivered_mail_link(mail, "Activate").request_uri

    user = User.find_by!(email: "new@example.com")
    expect(page).to have_current_path(user_path(user))
    expect(page).to have_css(".alert-success", text: "Account activated!")
    expect(page).to have_css("#account")
    expect(user).to be_activated
  end
end
