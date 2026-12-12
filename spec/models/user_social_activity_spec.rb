# frozen_string_literal: true

require "rails_helper"

RSpec.describe User do
  let(:user) { create(:user) }
  let(:other) { create(:user) }

  it "フォローと解除を双方の関連一覧に反映する" do
    expect(user.following?(other)).to be(false)

    user.follow(other)
    expect(user.reload.following?(other)).to be(true)
    expect(user.following).to contain_exactly(other)
    expect(other.reload.followers).to contain_exactly(user)

    user.unfollow(other)
    expect(user.reload.following?(other)).to be(false)
    expect(user.following).to be_empty
    expect(other.reload.followers).to be_empty
  end

  it "自分自身をフォローできない" do
    user

    expect { user.follow(user) }.not_to change(Relationship, :count)
    expect(user.following?(user)).to be(false)
  end

  it "削除時に自分の投稿と両方向のフォロー関係を削除する" do
    own_post = create(:micropost, user: user)
    other_post = create(:micropost, user: other)
    outgoing = Relationship.create!(follower: user, followed: other)
    incoming = Relationship.create!(follower: other, followed: user)
    unrelated = Relationship.create!(follower: other, followed: create(:user))

    user.destroy!

    expect(Micropost.exists?(own_post.id)).to be(false)
    expect(Micropost.exists?(other_post.id)).to be(true)
    expect(Relationship.where(id: [outgoing.id, incoming.id, unrelated.id])).to contain_exactly(unrelated)
  end

  it "フィードには自分とフォロー相手の投稿だけを新着順に含める" do
    user.follow(other)
    own_post = create(:micropost, user: user, created_at: 2.days.ago)
    followed_post = create(:micropost, user: other, created_at: 1.day.ago)
    follower = create(:user)
    follower.follow(user)
    create(:micropost, user: follower, created_at: 1.hour.ago)

    expect(user.feed.to_a).to eq([followed_post, own_post])

    user.unfollow(other)
    expect(user.feed.to_a).to eq([own_post])
  end
end
