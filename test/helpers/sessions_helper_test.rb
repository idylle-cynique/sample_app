require 'test_helper'

class SessionsHelperTest < ActionView::TestCase
  def setup
    @user = users(:michael)
    @user.remember
    write_remember_cookies(@user)
  end

  test 'current_user returns right user when session is nil' do
    # セッションが空の場合は正しいユーザを検出するようにする
    assert_equal @user, current_user
    assert user_logged_in?
  end

  test 'current_user returns nil when remember digest is wrong' do
    # ダイジェストに誤りがある場合はnilを返すようにする
    @user.update_attribute(:remember_digest, User.digest(User.new_token))
    assert_nil current_user
  end
end
