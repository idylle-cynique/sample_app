class SessionsController < ApplicationController
  # ログインフォームを表示する。
  def new; end

  # フォームの認証情報を確認し、有効化済みならログイン、失敗時はエラーを返す。
  def create
    user = User.find_by(email: params[:session][:email].downcase)
    case user&.with_lock { prepare_user_session(user) }
    when :authenticated
      start_user_session(user)
    when :unactivated
      redirect_unactivated_user
    else
      render_invalid_credentials
    end
  end

  # ログイン中ならセッションを解除し、ルートへ 303 でリダイレクトする。
  def destroy
    log_out
    redirect_to root_url, status: :see_other
  end

  private

  # 行ロックの取得後に認証し、成功時は Remember me の設定を保存する。
  def prepare_user_session(user)
    return unless user.authenticate(params[:session][:password])
    return :unactivated unless user.activated?

    remember_me? ? user.remember : user.forget
    :authenticated
  end

  # 保存済みの認証情報で Cookie とセッションを切り替え、遷移先にリダイレクトする。
  def start_user_session(user)
    forwarding_url = session[:forwarding_url]
    reset_session
    remember_me? ? write_remember_cookies(user) : delete_remember_cookies
    log_in user
    flash[:success] = 'Logged in.'
    redirect_to forwarding_url || user
  end

  def remember_me?
    params[:session][:remember_me] == '1'
  end

  # 送信されたメールアドレスを保持してログインフォームを 422 で再表示する。
  def render_invalid_credentials
    @email = params[:session][:email]
    flash.now[:danger] = 'Invalid email/password combination'
    render 'new', status: :unprocessable_entity
  end

  def redirect_unactivated_user
    message = 'Account is not activated?'
    message += 'Check your email for the activation link.'
    flash[:warning] = message
    redirect_to root_url
  end
end
