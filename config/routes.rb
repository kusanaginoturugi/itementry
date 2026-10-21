Rails.application.routes.draw do
  resources :books do
    member do
      patch :use
    end
  end
  root "receipts#index"

  resource :session, only: %i[ new destroy ]
  get "auth/authentik", to: "sessions#authentik", as: :authentik_login
  get "auth/callback", to: "sessions#callback", as: :authentik_callback

  resources :report_groups, only: %i[ index new create edit update ]
  resources :receipt_details do
    collection do
      get :summary
      get :summary_by_item_type
      get :payment_report
    end
  end
  resources :receipts
  resources :items do
    member do
      patch :activate
    end

    collection do
      get :lookup
      get :codes
    end
  end

  post "maintenance/receipt_details_refresh", to: "maintenance#receipt_details_refresh", as: :receipt_details_refresh
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
