require "csv"

class ReceiptsController < ApplicationController
  before_action :set_receipt, only: %i[ show edit update destroy ]
  before_action :set_receipt_navigation, only: %i[ show ]
  before_action :set_items, only: %i[ new edit create update ]
  before_action :set_books, only: %i[ index new edit create update ]
  helper_method :sort_column, :sort_direction, :toggle_direction_for

  # GET /receipts or /receipts.json
  def index
    scoped = Receipt
      .includes(:receipt_details)
      .left_joins(:receipt_details)
      .group("receipts.id")
    scoped = scoped.where(book_id: @selected_book_id) if @selected_book_id.present?
    @receipts = scoped.order(order_clause)
    @line_counts_by_receipt = ReceiptDetail.where(receipt_id: @receipts).group(:receipt_id).count
    @line_counts_by_receipt.default = 0
    @line_counts_total = @line_counts_by_receipt.values.sum

    respond_to do |format|
      format.html
      format.csv do
        send_data build_csv(@receipts, @line_counts_by_receipt),
                  filename: "receipts-#{csv_book_label}-#{Time.zone.now.strftime('%Y%m%d%H%M%S')}.csv",
                  disposition: :attachment
      end
    end
  end

  # GET /receipts/1 or /receipts/1.json
  def show
  end

  # GET /receipts/new
  def new
    @receipt = Receipt.new(name: Receipt.next_name, book: Book.current)
    @receipt.receipt_details.build
  end

  # GET /receipts/1/edit
  def edit
    @receipt.receipt_details.build if @receipt.receipt_details.empty?
  end

  # POST /receipts or /receipts.json
  def create
    @receipt = Receipt.new(receipt_params)

    respond_to do |format|
      if @receipt.save
        format.html { redirect_to new_receipt_path, notice: "レシートを登録しました。続けて入力できます。" }
        format.json { render :show, status: :created, location: @receipt }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @receipt.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /receipts/1 or /receipts/1.json
  def update
    respond_to do |format|
      if @receipt.update(receipt_params)
        format.html { redirect_to @receipt, notice: "レシートを更新しました。", status: :see_other }
        format.json { render :show, status: :ok, location: @receipt }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @receipt.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /receipts/1 or /receipts/1.json
  def destroy
    @receipt.destroy!

    respond_to do |format|
      format.html { redirect_to receipts_path, notice: "レシートを削除しました。", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_receipt
      @receipt = Receipt.find(params.expect(:id))
    end

    def set_items
      @items = Item.active.order(:item_code)
    end

    def set_books
      @books = available_books
      @current_book = @books.find_by(is_use: true)
      @selected_book_id = selected_book_id(@books, @current_book&.id)
    end

    # Only allow a list of trusted parameters through.
    def receipt_params
      params.require(:receipt).permit(
        :name,
        :book_id,
        receipt_details_attributes: %i[
          id item_id item_code item_name count value sum_value _destroy
        ]
      )
    end

    def sort_column
      %w[name line_count total_value].include?(params[:sort]) ? params[:sort] : "name"
    end

    def sort_direction
      %w[asc desc].include?(params[:direction]) ? params[:direction] : "desc"
    end

    def toggle_direction_for(column)
      return "asc" unless sort_column == column

      sort_direction == "asc" ? "desc" : "asc"
    end

    def order_clause
      case sort_column
      when "line_count"
        sort_direction == "asc" ? Arel.sql("COUNT(receipt_details.id) ASC") : Arel.sql("COUNT(receipt_details.id) DESC")
      when "total_value"
        { total_value: sort_direction }
      else
        Receipt.name_order_clause(sort_direction)
      end
    end

    def build_csv(receipts, line_counts_by_receipt)
      CSV.generate(headers: true) do |csv|
        csv << [ "レシート番号", "行数", "金額" ]
        receipts.each do |receipt|
          csv << [
            receipt.name,
            line_counts_by_receipt[receipt.id].to_i,
            receipt.total_value
          ]
        end
      end
    end

    def csv_book_label
      @selected_book_id.present? ? @books.find(@selected_book_id).title : "all"
    end

    def available_books
      Book.where(is_lock: false).order(:id)
    end

    def selected_book_id(books, fallback_id)
      raw_id = params.key?(:book_id) ? params[:book_id].presence : fallback_id
      return unless raw_id.present?

      books.exists?(id: raw_id) ? raw_id : nil
    end

    def set_receipt_navigation
      @previous_receipt = Receipt.where("id < ?", @receipt.id).order(id: :desc).first
      @next_receipt = Receipt.where("id > ?", @receipt.id).order(id: :asc).first
    end
end
