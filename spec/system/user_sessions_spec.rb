# frozen_string_literal: true

require "rails_helper"

RSpec.describe "ブラウザーでのログインとログアウト" do
  let(:user) { create(:user, activated: true) }

  it "誤ったパスワードで失敗した後に本人のプロフィールへログインできる" do
    submit_login(password: "wrong password")

    expect(page).to have_css(".alert-danger", text: "Invalid email/password combination")
    expect(page).to have_field("session_email", with: user.email)

    fill_in "session_password", with: user.password
    click_button "Log in"

    expect(page).to have_current_path(user_path(user))
    expect(page).to have_css("#account")
  end

  it "永続 Cookie で別のブラウザーに復元でき、ログアウト後は復元できない" do
    submit_login(remember_me: true)
    expect(page).to have_current_path(user_path(user))

    remembered_cookies = browser_context.cookies.select { |cookie| %w[user_id remember_token].include?(cookie["name"]) }
    expect(remembered_cookies.map { |cookie| cookie["name"] }).to contain_exactly("user_id", "remember_token")
    Capybara.using_session(:secondary_browser) do
      browser_context.add_cookies(remembered_cookies)
      visit edit_user_path(user)
      expect(page).to have_current_path(edit_user_path(user))
      expect(page).to have_button("Save my changes")

      find("#account").click
      click_link "Log out"
      expect(page).to have_link("Log in", href: login_path)
    end

    visit edit_user_path(user)
    expect(page).to have_current_path(edit_user_path(user))

    browser_context.clear_cookies(name: Rails.application.config.session_options.fetch(:key))
    visit edit_user_path(user)
    expect(page).to have_current_path(login_path)
  end

  it "Remember me をオフにするとセッション Cookie の消去後はゲストになる" do
    submit_login
    expect(page).to have_current_path(user_path(user))

    expect(browser_context.cookies.map { |cookie| cookie["name"] }).not_to include(
      "user_id", "remember_token"
    )
    Capybara.using_session(:secondary_browser) do
      visit edit_user_path(user)
      expect(page).to have_current_path(login_path)
    end

    browser_context.clear_cookies(name: Rails.application.config.session_options.fetch(:key))
    visit edit_user_path(user)

    expect(page).to have_current_path(login_path)
  end

  private

  # 現在の Capybara セッションに対応する Playwright のブラウザーコンテキストを返す。
  def browser_context
    page.driver.with_playwright_page(&:context)
  end

  # ブラウザーで認証情報と記憶設定を入力してログインフォームを送信する。
  def submit_login(password: user.password, remember_me: false)
    visit login_path
    fill_in "session_email", with: user.email
    fill_in "session_password", with: password
    find(:checkbox, "session_remember_me").set(remember_me)
    click_button "Log in"
  end
end
