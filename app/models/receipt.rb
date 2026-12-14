class Receipt < ApplicationRecord
  belongs_to :book
  has_many :receipt_details, dependent: :destroy

  accepts_nested_attributes_for :receipt_details, allow_destroy: true

  before_validation :assign_default_name, on: :create
  before_validation :assign_default_book
  before_validation :discard_blank_or_zero_details
  before_validation :calculate_totals
  before_save :calculate_totals

  validates :name, presence: true, format: { with: /\A\d+\z/, message: "は数字のみで入力してください" }
  validates :total_count, :total_value, presence: true

  private

  def calculate_totals
    valid_details = receipt_details.reject(&:marked_for_destruction?)
    self.total_count = valid_details.sum { |detail| detail.count.to_i }
    self.total_value = valid_details.sum { |detail| detail.sum_value.to_i }
  end

  def assign_default_book
    self.book ||= Book.default
  end

  def assign_default_name
    return if name.present?

    self.name = self.class.next_name
  end

  def discard_blank_or_zero_details
    receipt_details.each do |detail|
      next if detail.marked_for_destruction?

      code = detail.item_code.to_s.strip
      count = detail.count.to_i
      detail.mark_for_destruction if code.blank? || count.zero?
    end
  end

  class << self
    def next_name(book: Book.current)
      scope = book ? where(book_id: book.id) : all
      last_value = scope.pluck(:name).filter { |name| name.to_s.match?(/\A\d+\z/) }.map(&:to_i).max.to_i
      (last_value + 1).to_s
    end

    def name_order_clause(direction)
      if direction.to_s == "asc"
        Arel.sql("CAST(receipts.name AS INTEGER) ASC, receipts.name ASC")
      else
        Arel.sql("CAST(receipts.name AS INTEGER) DESC, receipts.name DESC")
      end
    end
  end
end
