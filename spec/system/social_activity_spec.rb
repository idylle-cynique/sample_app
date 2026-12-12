# frozen_string_literal: true

require "rails_helper"

RSpec.describe "ブラウザーでの投稿とフォロー" do
  let(:user) { create(:user, activated: true) }

  before do
    visit login_path
    fill_in "session_email", with: user.email
    fill_in "session_password", with: user.password
    click_button "Log in"
    expect(page).to have_current_path(user_path(user))
  end

  it "投稿を作成し、プロフィールから削除できる" do
    visit root_path
    fill_in "micropost_content", with: "My browser post"
    click_button "Post"

    expect(page).to have_css(".microposts .content", text: "My browser post")
    micropost = user.microposts.find_by!(content: "My browser post")

    visit user_path(user)
    within "#micropost-#{micropost.id}" do
      accept_confirm("You sure?") { click_link "delete" }
    end

    expect(page).to have_no_css("#micropost-#{micropost.id}")
    expect(Micropost.exists?(micropost.id)).to be(false)
  end

  it "フォローと解除がボタン、件数、ホームのフィードに反映される" do
    other = create(:user, activated: true)
    post = create(:micropost, user: other)
    post_selector = "#micropost-#{post.id}"

    visit root_path
    expect(page).to have_no_css(post_selector)

    visit user_path(other)
    within("#follow_form") { click_button "Follow" }
    expect(page).to have_button("Unfollow")
    expect(page).to have_css("#followers", exact_text: "1")
    expect(page).to have_current_path(user_path(other))

    click_link "Home"
    expect(page).to have_css("#following", exact_text: "1")
    expect(page).to have_css(post_selector, text: post.content)

    visit user_path(other)
    within("#follow_form") { click_button "Unfollow" }
    expect(page).to have_button("Follow", exact: true)
    expect(page).to have_css("#followers", exact_text: "0")
    expect(page).to have_current_path(user_path(other))

    click_link "Home"
    expect(page).to have_css("#following", exact_text: "0")
    expect(page).to have_no_css(post_selector)
    expect(user.reload.following).to be_empty
  end
end
