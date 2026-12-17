pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "bootstrap", to: "bootstrap.min.js" # Bootstrap 5 bundle (includes Popper) from the bootstrap gem
pin_all_from "app/javascript/controllers", under: "controllers"
