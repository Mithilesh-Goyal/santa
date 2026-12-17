Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  get "health" => "health#show"

  devise_for :users,
             path: "admin",
             path_names: { sign_in: "login", sign_out: "logout", sign_up: "register" },
             controllers: { registrations: "users/registrations" }

  namespace :admin do
    root "events#index"

    resources :events do
      resources :participants, only: [ :create, :edit, :update, :destroy ] do
        collection { post :bulk }
        member { post :regenerate_link }
      end

      resource :assignments, only: [ :new, :create, :show, :destroy ] do
        get :confirm_reset
      end
    end
  end

  # Public participant links: /invitations/<unguessable token>
  resources :invitations, only: :show, param: :token do
    member { post :reveal }
  end

  # Sealed Santa: the draw is private. Creators manage events; participants only ever see /secret/<token>.
  resources :sealed_events, path: "sealed", only: [ :index, :new, :create, :show, :destroy ] do
    resources :participants, controller: "sealed_participants", only: [] do
      member { post :resend }
    end
  end
  get "secret/:token", to: "sealed_invitations#show", as: :sealed_invitation
  post "secret/:token/reveal", to: "sealed_invitations#reveal", as: :reveal_sealed_invitation

  %w[403 404 410 422 429 500].each do |code|
    match code, to: "errors#show", code: code, via: :all
  end

  root "pages#home"
end
