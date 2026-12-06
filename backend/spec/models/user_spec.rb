require "rails_helper"

RSpec.describe User, type: :model do
  describe "ユーザー名" do
    it "前後の空白を取り、小文字にそろえて保存する" do
      user = create(:user, username: "  Taro_01 ")
      expect(user.reload.username).to eq "taro_01"
    end

    it "英数字と _ の3〜30文字なら登録できる" do
      expect(build(:user, username: "abc")).to be_valid
      expect(build(:user, username: "a" * 30)).to be_valid
    end

    it "2文字・31文字・使えない文字は登録できない" do
      [ "ab", "a" * 31, "taro-1", "たろう" ].each do |username|
        user = build(:user, username:)
        expect(user).not_to be_valid, "#{username} が通ってしまった"
        expect(user.errors[:username]).to include "ユーザー名は英数字と _ で3〜30文字にしてください"
      end
    end
  end

  describe "パスワード" do
    it "8〜72文字なら登録できる" do
      expect(build(:user, password: "a" * 8)).to be_valid
      expect(build(:user, password: "a" * 72)).to be_valid
    end

    it "7文字・73文字は登録できない" do
      [ "a" * 7, "a" * 73 ].each do |password|
        expect(build(:user, password:)).not_to be_valid
      end
    end

    it "72 バイトを超える文字は登録できない（BCrypt が使うのは 72 バイトまで）" do
      expect(build(:user, password: "あ" * 25)).not_to be_valid
    end
  end

  describe "#record_failed_login!" do
    let(:user) { create(:user) }

    it "4回目まではロックしない" do
      4.times { user.record_failed_login! }
      expect(user).not_to be_locked
      expect(user.failed_login_count).to eq 4
    end

    it "5回目で15分ロックし、回数を0に戻す" do
      freeze_time do
        5.times { user.record_failed_login! }
        expect(user).to be_locked
        expect(user.locked_until).to eq 15.minutes.from_now
        expect(user.failed_login_count).to eq 0
      end
    end
  end
end
