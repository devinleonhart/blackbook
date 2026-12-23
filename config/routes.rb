Rails.application.routes.draw do
  # Health check endpoint for uptime monitoring
  get "up" => "rails/health#show", as: :rails_health_check

  match "/mcp", to: "tailnet_mcp/endpoint#handle", via: :all

  root to: "universes#index"

  # No sign-up: an admin adds each user. Users still edit or cancel their own account.
  Rails.application.deprecators.silence do
    devise_for :users, skip: :registrations,
                       controllers: { sessions: "users/sessions", passwords: "users/passwords" }
  end
  devise_scope :user do
    resource :registration, only: [:edit, :update, :destroy], path: "users",
                            controller: "devise/registrations", as: :user_registration
  end

  namespace :admin do
    root to: "dashboard#index"
    get "dedupe/images", to: "dedupe#images", as: :dedupe_images
    post "dedupe/images/dedupe_group", to: "dedupe#dedupe_group", as: :dedupe_images_dedupe_group
    post "dedupe/images/dedupe_universe", to: "dedupe#dedupe_universe", as: :dedupe_images_dedupe_universe
  end

  namespace :api do
    namespace :discord_imports do
      post "/images", to: "images#create"
    end
  end

  resources :users, only: [:index, :destroy] do
    member { patch :toggle_admin }
  end

  resources :universes, except: [:destroy] do
    resources :collaborations, only: [:create, :destroy], shallow: true
    resources :characters, except: [:index], shallow: true do
      resources :traits, except: [:new], shallow: true
    end

    resources :events, except: [:show], shallow: true
    get "timeline/compare", to: "timeline_comparisons#show", as: :timeline_compare
    get "timeline/characters", to: "character_timelines#index", as: :character_timelines
    get "timeline/characters/:character_id", to: "character_timelines#show", as: :character_timeline
    patch "timeline/characters/:character_id", to: "character_timelines#update"

    resources :images, except: [:index, :show, :new] do
      resources :appearances, only: [:create, :destroy], shallow: true
    end
  end

  # Random image from any universe the current user can access
  get "/random", to: "images#random", as: "random_image"

  # Favorites for the current user, grouped by universe
  get "/favorites", to: "favorites#index", as: "favorites"

  # Slideshow
  get "/slideshow", to: "slideshows#show", as: "slideshow"
  get "/slideshow/images", to: "slideshows#images", as: "slideshow_images"

  # Custom image routes for cleaner URLs
  get "/images/:id/:filename", to: "images#view", as: "view_image", constraints: { filename: /.*/ }

  get "404", to: "universes#index"
end
