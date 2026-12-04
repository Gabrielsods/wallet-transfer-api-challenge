Rails.application.routes.draw do
  constraints ->(req) { req.format == :json } do
    scope module: :api do
      resources :transfers, only: [ :index, :create, :show ]
    end
  end
end
