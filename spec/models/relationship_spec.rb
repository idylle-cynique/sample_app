# frozen_string_literal: true

require "rails_helper"

RSpec.describe Relationship do
  let(:follower) { create(:user) }
  let(:followed) { create(:user) }

  it "フォロー元とフォロー先の両方を必須にする" do
    expect(described_class.new(follower: follower, followed: followed)).to be_valid

    without_follower = described_class.new(followed: followed)
    expect(without_follower).not_to be_valid
    expect(without_follower.errors[:follower_id]).not_to be_empty

    without_followed = described_class.new(follower: follower)
    expect(without_followed).not_to be_valid
    expect(without_followed.errors[:followed_id]).not_to be_empty
  end

  it "同じフォロー元とフォロー先の重複をDB制約で拒否する" do
    pair = { follower_id: follower.id, followed_id: followed.id }
    existing = described_class.create!(pair)
    described_class.create!(follower: followed, followed: follower)

    expect do
      described_class.transaction(requires_new: true) do
        described_class.insert_all!([pair])
      end
    end.to raise_error(ActiveRecord::RecordNotUnique)

    expect(described_class.where(pair)).to contain_exactly(existing)
  end
end
