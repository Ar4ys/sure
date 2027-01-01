require "test_helper"

class LunchflowItem::ImporterCustomBaseUrlTest < ActiveSupport::TestCase
  setup do
    @family = families(:dylan_family)
    @item = LunchflowItem.create!(
      family: @family,
      name: "Custom base URL test",
      api_key: "test_key_123",
      status: :good
    )
    @lunchflow_account = @item.lunchflow_accounts.create!(
      account_id: "acct-window",
      name: "Linked checking",
      currency: "EUR"
    )
    @account = @family.accounts.create!(
      name: "Linked checking",
      balance: 10,
      currency: "EUR",
      accountable: Depository.new(subtype: "checking")
    )
    AccountProvider.create!(account: @account, provider: @lunchflow_account)

    @provider = mock("lunchflow_provider")
    @provider.stubs(:get_accounts).returns(
      accounts: [
        {
          id: @lunchflow_account.account_id,
          name: "Linked checking",
          currency: "EUR",
          status: "ACTIVE"
        }
      ]
    )
    @provider.stubs(:get_account_balance).returns(balance: { amount: "10", currency: "EUR" })
    @importer = LunchflowItem::Importer.new(@item, lunchflow_provider: @provider)
  end

  test "first sync with a custom base url fetches the whole history" do
    @item.update!(base_url: "http://bank-scraper:8585/api/lunchflow")

    @provider.expects(:get_account_transactions)
      .with(@lunchflow_account.account_id, has_entries(start_date: Time.at(0).utc))
      .returns(transactions: [])

    @importer.import
  end

  test "later syncs with a custom base url still fetch the whole history, whatever the start date" do
    @item.update!(base_url: "http://bank-scraper:8585/api/lunchflow", sync_start_date: 30.days.ago.to_date)
    @lunchflow_account.update!(
      raw_transactions_payload: [ { id: "tx-1", amount: -5, currency: "EUR", date: Date.current.to_s } ],
      transactions_synced_through: 1.hour.ago,
      history_synced_from: nil
    )

    @provider.expects(:get_account_transactions)
      .with(@lunchflow_account.account_id, has_entries(start_date: Time.at(0).utc))
      .returns(transactions: [])

    @importer.import
  end

  test "a sync window doesn't narrow the fetch with a custom base url" do
    @item.update!(base_url: "http://bank-scraper:8585/api/lunchflow")

    @provider.expects(:get_account_transactions)
      .with(@lunchflow_account.account_id, has_entries(start_date: Time.at(0).utc))
      .returns(transactions: [])

    LunchflowItem::Importer.new(@item, lunchflow_provider: @provider, sync_start_date: 3.days.ago.to_date).import
  end
end
