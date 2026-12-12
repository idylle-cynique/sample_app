module SessionsHelper
  # ユーザー ID とパスワード由来の照合値を保存し、通常セッションを開始する。
  def log_in(user)
    session[:user_id] = user.id
    session[:password_session_token] = user.password_session_token
  end

  # 通常セッションまたは永続 Cookie を照合し、認証済みユーザーか nil を返す。
  def current_user
    if session.key?(:password_session_token)
      user = User.find_by(id: session[:user_id])
      return user if user && session[:password_session_token] == user.password_session_token

      return nil
    elsif session[:user_id]
      session.delete(:user_id)
      session.delete(:session_token)
    end

    restore_remembered_user
  end

  # 指定ユーザーが現在の認証済みユーザーと一致するかを返す。
  def current_user?(user)
    user && user == current_user
  end

  # 現在ログイン状態にあるかどうか確認する
  def logged_in?
    !current_user.nil?
  end

  # 現在のブラウザーの通常セッションと、ユーザーの Remember me を失効させる。
  def log_out
    user = current_user
    return unless user

    user.with_lock do
      user.forget if session[:password_session_token] == user.password_session_token
    end

    delete_remember_cookies
    reset_session
  end

  # GETメソッドによるリクエストを受け取ったときは、リクエスト先のページURLを一時的に保存しておく
  def store_location
    session[:forwarding_url] = request.original_url if request.get?
  end

  private

  # 有効な永続 Cookie から通常セッションを復元し、ユーザーか nil を返す。
  def restore_remembered_user
    user_id = cookies.encrypted[:user_id]
    token = cookies[:remember_token]
    return if user_id.nil? || token.blank?

    user = User.find_by(id: user_id)
    return unless user&.authenticated?(:remember, token)

    log_in user
    user
  end

  # ユーザー ID と発行済みトークンを永続 Cookie に保存する。
  def write_remember_cookies(user)
    cookies.permanent.encrypted[:user_id] = user.id
    cookies.permanent[:remember_token] = user.remember_token
  end

  # Remember me のユーザー ID とトークンの Cookie を削除する。
  def delete_remember_cookies
    cookies.delete(:user_id)
    cookies.delete(:remember_token)
  end
end
