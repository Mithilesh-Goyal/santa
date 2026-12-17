class User < ApplicationRecord
  devise :database_authenticatable, :registerable, :rememberable, :validatable, :lockable

  enum :role, { admin: 0 }, default: :admin

  has_many :events, dependent: :destroy
  has_many :sealed_events, dependent: :destroy
  has_many :audit_events, dependent: :nullify

  validates :name, presence: true, length: { maximum: 80 }
end
