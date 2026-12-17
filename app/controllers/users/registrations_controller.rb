module Users
  class RegistrationsController < Devise::RegistrationsController
    before_action :ensure_registration_open, only: [ :new, :create ]
    before_action :configure_permitted_parameters

    protected

    # Set REGISTRATION_OPEN=false once your own account exists to stop strangers signing up.
    def ensure_registration_open
      return if ActiveModel::Type::Boolean.new.cast(ENV.fetch("REGISTRATION_OPEN", "true"))

      redirect_to new_user_session_path, alert: "Registration is closed. Ask the site owner for access."
    end

    def configure_permitted_parameters
      devise_parameter_sanitizer.permit(:sign_up, keys: [ :name ])
      devise_parameter_sanitizer.permit(:account_update, keys: [ :name ])
    end
  end
end
