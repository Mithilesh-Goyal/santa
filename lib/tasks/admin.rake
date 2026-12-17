namespace :admin do
  desc "Create an admin account: rails admin:create EMAIL=you@example.com NAME='Your Name' PASSWORD='at least 10 chars'"
  task create: :environment do
    email = ENV["EMAIL"].to_s
    user = User.new(email: email, name: ENV.fetch("NAME", email.split("@").first.to_s), password: ENV["PASSWORD"], password_confirmation: ENV["PASSWORD"])

    if user.save
      puts "Created admin #{user.email}"
    else
      abort "Could not create admin: #{user.errors.full_messages.to_sentence}"
    end
  end
end
