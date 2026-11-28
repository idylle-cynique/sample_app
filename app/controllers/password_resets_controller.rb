class PasswordResetsController < ApplicationController
  before_action :set_user,         only: [:edit, :update]
  before_action :valid_user,       only: :edit
  before_action :check_expiration, only: :edit

  def new; end

  def create
    @user = User.find_by(email: params[:password_reset][:email].downcase)
    if @user
      @user.create_reset_digest
      @user.send_password_reset_email
      flash[:info] = 'Email sent with password reset instructions'
      redirect_to root_url
    else
      flash.now[:danger] = 'Email address not found'
      render 'new', status: :unprocessable_entity
    end
  end

  def edit; end

  # 再設定リクエストを検証し、成功時はログイン、入力エラー時はフォームを再表示する。
  def update
    return redirect_to(root_url) unless @user

    saved = @user.with_lock do
      valid_user
      check_expiration unless performed?
      save_reset_password unless performed?
    end
    return if performed?
    return complete_password_reset if saved

    render 'edit', status: :unprocessable_entity
  end

  private

  # パスワードと失効情報を同じトランザクションで保存し、入力エラー時は false を返す。
  def save_reset_password
    if params[:user][:password].empty?
      @user.errors.add(:password, "can't be empty")
      return false
    end

    @user.update(user_params.merge(reset_digest: nil, remember_digest: nil))
  end

  # 再設定後に永続 Cookie を削除し、新しい通常セッションでプロフィールへ移動する。
  def complete_password_reset
    delete_remember_cookies
    reset_session
    log_in @user
    flash[:success] = 'Password has been reset'
    redirect_to @user
  end

  def user_params
    params.require(:user).permit(:password, :password_confirmation)
  end

  # 再設定の対象ユーザーをメールアドレスで検索する
  def set_user
    @user = User.find_by(email: params[:email])
  end

  # 有効なユーザであるかどうかチェックする
  def valid_user
    redirect_to root_url unless @user&.activated? && @user.authenticated?(:reset, params[:id])
  end

  # リクエストに使われたトークンが失効していないかチェックする
  def check_expiration
    return unless @user.password_reset_expired?

    flash[:danger] = 'password reset has expired'
    redirect_to new_password_reset_url
  end
end
