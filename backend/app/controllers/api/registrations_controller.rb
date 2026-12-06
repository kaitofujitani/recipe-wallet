module Api
  # ユーザー登録（A-01）
  class RegistrationsController < ApplicationController
    allow_unauthenticated_access

    def create
      @user = User.new(params.permit(:username, :password))
      return render_validation_error(@user) if @user.invalid?
      return render_username_taken if User.exists?(username: @user.username)

      @user.save!
      start_new_session_for(@user)
      render "api/users/show", status: :created
    rescue ActiveRecord::RecordNotUnique
      # ほぼ同時に同じユーザー名で登録されたとき
      render_username_taken
    end

    private
      def render_username_taken
        render_error(:conflict, "CONFLICT", "このユーザー名は使われています",
                     field_errors: [ { field: "username", message: "このユーザー名は使われています" } ])
      end
  end
end
