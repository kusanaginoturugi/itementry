require "test_helper"
require "csv"

class ReceiptDetailsControllerTest < ActionDispatch::IntegrationTest
  test "payment report splits center and prayer totals by report group" do
    group = report_groups(:goma_wood)
    center_item = Item.create!(
      item_code: "100001",
      name: "護摩センター商品",
      value: 100,
      item_type: 1,
      refund: 0,
      report_group: group
    )
    prayer_item = Item.create!(
      item_code: "700001",
      name: "祈願会商品",
      value: 200,
      item_type: 7,
      refund: 0,
      report_group: group
    )
    receipt = Receipt.create!(name: "99", book: books(:unclassified))
    receipt.receipt_details.create!(item: center_item, item_code: center_item.item_code, item_name: center_item.name, count: 2, value: 100)
    receipt.receipt_details.create!(item: prayer_item, item_code: prayer_item.item_code, item_name: prayer_item.name, count: 3, value: 200)

    get payment_report_receipt_details_url(book_id: books(:unclassified).id)

    assert_response :success
    assert_select "tbody tr" do |rows|
      row = rows.find { |candidate| candidate.text.include?(group.name) }
      assert_includes row.text, "2"
      assert_includes row.text, "200"
      assert_includes row.text, "3"
      assert_includes row.text, "600"
      assert_includes row.text, "5"
      assert_includes row.text, "800"
    end
  end

  test "payment report csv is downloadable" do
    get payment_report_receipt_details_url(format: :csv)

    assert_response :success
    assert_includes response.body, "護摩センター"
    assert_includes response.body, report_groups(:goma_wood).name
  end

  setup do
    @receipt_detail = receipt_details(:one)
  end

  test "should get index" do
    get receipt_details_url
    assert_response :success

    assert_select "tbody tr[data-controller='clickable-row'][data-clickable-row-url-value]"
    assert_select "a", text: "編集", count: 0
  end

  test "should get summary" do
    get summary_receipt_details_url
    assert_response :success
  end

  test "locked books are not selectable in index filter" do
    get receipt_details_url
    assert_response :success

    option_values = css_select("select[name='book_id'] option").map { |opt| opt["value"] }.compact
    refute_includes option_values, books(:locked_book).id.to_s
  end

  test "index sorts receipt names numerically" do
    ReceiptDetail.delete_all
    Receipt.delete_all

    %w[10 2 1].each do |name|
      receipt = Receipt.create!(name: name, book: books(:unclassified))
      receipt.receipt_details.create!(
        item: items(:one),
        item_code: items(:one).item_code,
        item_name: items(:one).name,
        count: 1,
        value: 100
      )
    end

    get receipt_details_url(sort: "receipt_name", direction: "asc")
    assert_response :success
    names = css_select("tbody tr td:first-child").map { |td| td.text.strip }
    assert_equal [ "1", "2", "10" ], names

    get receipt_details_url(sort: "receipt_name", direction: "desc")
    assert_response :success
    names = css_select("tbody tr td:first-child").map { |td| td.text.strip }
    assert_equal [ "10", "2", "1" ], names
  end

  test "index can filter by item_name" do
    ReceiptDetail.delete_all
    Receipt.delete_all
    Item.delete_all

    hammer = Item.create!(item_code: "100", name: "金槌", value: 100, item_type: 1, refund: 10, is_variable_value: false)
    saw = Item.create!(item_code: "200", name: "のこぎり", value: 200, item_type: 2, refund: 20, is_variable_value: false)

    receipt = Receipt.create!(name: "10", book: books(:unclassified))
    receipt.receipt_details.create!(item: hammer, item_code: hammer.item_code, item_name: hammer.name, count: 1, value: 100, sum_value: 100)
    receipt.receipt_details.create!(item: saw, item_code: saw.item_code, item_name: saw.name, count: 1, value: 200, sum_value: 200)

    get receipt_details_url(item_name: "金")
    assert_response :success

    assert_select "input[name='item_name'][value='金']"
    names = css_select("tbody tr td:nth-child(3)").map { |td| td.text.strip }
    assert_equal [ "金槌" ], names
  end

  test "index csv exports visible rows with japanese headers" do
    ReceiptDetail.delete_all
    Receipt.delete_all
    Item.delete_all

    hammer = Item.create!(item_code: "100", name: "金槌", value: 100, item_type: 1, refund: 10, is_variable_value: false)
    gold_saw = Item.create!(item_code: "200", name: "金のこぎり", value: 200, item_type: 2, refund: 20, is_variable_value: false)
    public_item = Item.create!(item_code: "300", name: "金やすり", value: 300, item_type: 3, refund: 30, is_variable_value: false)

    r1 = Receipt.create!(name: "10", book: books(:unclassified))
    r1.receipt_details.create!(item: hammer, item_code: hammer.item_code, item_name: hammer.name, count: 1, value: 100)

    r2 = Receipt.create!(name: "20", book: books(:unclassified))
    r2.receipt_details.create!(item: gold_saw, item_code: gold_saw.item_code, item_name: gold_saw.name, count: 2, value: 200)

    r3 = Receipt.create!(name: "30", book: books(:public_book))
    r3.receipt_details.create!(item: public_item, item_code: public_item.item_code, item_name: public_item.name, count: 3, value: 300)

    get receipt_details_url(format: :csv), params: { item_name: "金", sort: "sum_value", direction: "desc" }
    assert_response :success
    assert_equal "text/csv", response.media_type
    assert_match(/filename\*=UTF-8''receipt_details-%E6%9C%AA%E5%88%86%E9%A1%9E-\d{14}\.csv/, response.headers["Content-Disposition"])

    rows = CSV.parse(response.body, headers: true)
    assert_equal [ "レシート番号", "道具コード", "道具名", "個数", "単価", "小計" ], rows.headers
    assert_equal [ "20", "10" ], rows.map { |row| row["レシート番号"] }
    assert_equal [ "200", "100" ], rows.map { |row| row["道具コード"] }
    assert_equal [ "金のこぎり", "金槌" ], rows.map { |row| row["道具名"] }
    assert_equal [ "2", "1" ], rows.map { |row| row["個数"] }
    assert_equal [ "200", "100" ], rows.map { |row| row["単価"] }
    assert_equal [ "400", "100" ], rows.map { |row| row["小計"] }
  end

  test "summary can sort by total_value desc" do
    get summary_receipt_details_url(sort: "total_value", direction: "desc")
    assert_response :success
    codes = css_select("tbody tr td:first-child").map { |td| td.text.strip }
    assert_equal codes.sort.reverse, codes
  end

  test "summary defaults to current book when no book_id param" do
    Book.update_all(is_use: false)
    books(:public_book).update!(is_use: true)
    ReceiptDetail.delete_all
    Receipt.delete_all

    r1 = Receipt.create!(name: "10", book: books(:unclassified))
    r1.receipt_details.create!(item: items(:one), item_code: "001", item_name: "A", count: 1, value: 100, sum_value: 100)

    r2 = Receipt.create!(name: "20", book: books(:public_book))
    r2.receipt_details.create!(item: items(:two), item_code: "002", item_name: "B", count: 2, value: 200, sum_value: 400)

    get summary_receipt_details_url
    assert_response :success
    codes = css_select("tbody tr td:first-child").map { |td| td.text.strip }
    assert_equal [ "002" ], codes
  end

  test "should get summary csv" do
    get summary_receipt_details_url(format: :csv)
    assert_response :success
    assert_equal "text/csv", response.media_type
  end

  test "should get summary by item type with filters" do
    ReceiptDetail.delete_all
    Receipt.delete_all
    Item.delete_all

    item_a = Item.create!(item_code: "100", name: "A", value: 100, item_type: 1, refund: 10)
    item_b = Item.create!(item_code: "200", name: "B", value: 200, item_type: 2, refund: 20)

    r1 = Receipt.create!(name: "10", book: books(:unclassified))
    r1.receipt_details.create!(item: item_a, item_code: item_a.item_code, item_name: item_a.name, item_type: item_a.item_type, count: 1, value: 100, sum_value: 100, refund: 10, sum_refund: 10, sum_payment: 90)
    r1.receipt_details.create!(item: item_b, item_code: item_b.item_code, item_name: item_b.name, item_type: item_b.item_type, count: 2, value: 200, sum_value: 400, refund: 20, sum_refund: 40, sum_payment: 360)

    get summary_by_item_type_receipt_details_url(item_type: item_a.item_type)
    assert_response :success

    assert_select "select[name='item_type'] option[selected]", value: item_a.item_type.to_s
    assert_includes response.body, "還付単価"
    assert_includes response.body, "還付合計"
    assert_includes response.body, "支払合計"

    codes = css_select("tbody tr td:first-child").map { |td| td.text.strip }
    assert_equal [ item_a.item_code ], codes

    refund_values = css_select("tbody tr td:nth-child(5)").map { |td| td.text.strip }
    assert_equal [ "10" ], refund_values
  end

  test "should render pdf for summary by item type" do
    get summary_by_item_type_receipt_details_url(format: :pdf)
    assert_response :success
    assert_includes [ "application/pdf", "text/html" ], response.media_type
  end

  test "should render csv for summary by item type with label in filename" do
    ReceiptDetail.delete_all
    Receipt.delete_all
    Item.delete_all

    item_a = Item.create!(item_code: "100", name: "A", value: 100, item_type: 1, refund: 10, is_variable_value: false)
    item_b = Item.create!(item_code: "200", name: "B", value: 200, item_type: 2, refund: 20, is_variable_value: false)

    r1 = Receipt.create!(name: "10", book: books(:unclassified))
    r1.receipt_details.create!(item: item_a, item_code: item_a.item_code, item_name: item_a.name, item_type: item_a.item_type, count: 1, value: 100, sum_value: 100, refund: 10, sum_refund: 10, sum_payment: 90)
    r1.receipt_details.create!(item: item_b, item_code: item_b.item_code, item_name: item_b.name, item_type: item_b.item_type, count: 2, value: 200, sum_value: 400, refund: 20, sum_refund: 40, sum_payment: 360)

    get summary_by_item_type_receipt_details_url(format: :csv, item_type: item_a.item_type)
    assert_response :success
    assert_equal "text/csv", response.media_type
    filename = response.headers["Content-Disposition"] || response.headers["content-disposition"]
    encoded_label = ERB::Util.url_encode(ITEM_TYPE_LABELS[item_a.item_type])
    assert filename.present?
    assert filename.include?(encoded_label) || filename.include?(ITEM_TYPE_LABELS[item_a.item_type])

    lines = response.body.split("\n")
    assert_equal "item_code,item_name,total_count,total_value,refund,total_sum_refund,total_sum_payment", lines.first
    data_line = lines.find { |l| l.include?(item_a.item_code) }
    assert_includes data_line, "\"100\""
    assert_includes data_line, "\"1\""
    assert_includes data_line, "\"100\""
    assert_includes data_line, "\"10\""
    assert_includes data_line, "\"10\""
    assert_includes data_line, "\"90\""
  end

  test "should get new" do
    get new_receipt_detail_url
    assert_response :success
  end

  test "should create receipt_detail" do
    assert_difference("ReceiptDetail.count") do
      post receipt_details_url, params: {
        receipt_detail: {
          receipt_id: receipts(:one).id,
          item_id: items(:one).id,
          item_code: "0001",
          item_name: "追加",
          count: 2,
          value: 10,
          sum_value: 20
        }
      }
    end

    assert_redirected_to receipt_detail_url(ReceiptDetail.last)
  end

  test "should show receipt_detail" do
    get receipt_detail_url(@receipt_detail)
    assert_response :success
  end

  test "should get edit" do
    get edit_receipt_detail_url(@receipt_detail)
    assert_response :success
  end

  test "should update receipt_detail" do
    patch receipt_detail_url(@receipt_detail), params: {
      receipt_detail: {
        receipt_id: receipts(:one).id,
        item_id: items(:two).id,
        item_name: "修正",
        count: 3,
        value: 5,
        sum_value: 15
      }
    }
    assert_redirected_to receipt_detail_url(@receipt_detail)
  end

  test "should destroy receipt_detail" do
    assert_difference("ReceiptDetail.count", -1) do
      delete receipt_detail_url(@receipt_detail)
    end

    assert_redirected_to receipt_details_url
  end
end
