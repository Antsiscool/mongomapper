# frozen_string_literal: true

require 'spec_helper'
require 'support/models'

module AssociationsSpec
  describe "Associations" do
    it "should allow changing class names" do
      class AwesomeUser
        include MongoMapper::Document

        many :posts, :class_name => 'AssociationsSpec::AwesomePost', :foreign_key => :creator_id
      end
      AwesomeUser.collection.drop

      class AwesomeTag
        include MongoMapper::EmbeddedDocument

        key :name, String
        key :post_id, ObjectId

        belongs_to :post, :class_name => 'AssociationsSpec::AwesomeUser'
      end

      class AwesomePost
        include MongoMapper::Document

        key :creator_id, ObjectId

        belongs_to :creator, :class_name => 'AssociationsSpec::AwesomeUser'
        many :tags, :class_name => 'AssociationsSpec::AwesomeTag', :foreign_key => :post_id
      end

      AwesomeUser.collection.drop
      AwesomePost.collection.drop

      user = AwesomeUser.create
      tag1 = AwesomeTag.new(:name => 'awesome')
      tag2 = AwesomeTag.new(:name => 'grand')
      post1 = AwesomePost.create(:creator => user, :tags => [tag1])
      post2 = AwesomePost.create(:creator => user, :tags => [tag2])

      user.reload
      user.posts.should == [post1, post2]

      post1 = post1.reload
      post1.tags.should == [tag1]
    end

    it "should not write to the class when associations are read" do
      parent = Doc()
      child  = Class.new(parent)

      [parent, child].each do |klass|
        lambda {
          klass.associations
          klass.embedded_associations
        }.should_not change { klass.instance_variables.map { |ivar| klass.instance_variable_get(ivar) } }
      end
    end

    it "should allow an association to a class that is not defined yet" do
      klass = Doc() { many :late_items }
      klass.associations[:late_items].class_name.should == 'LateItem'

      begin
        ::LateItem = EDoc('LateItem')
        klass.embedded_associations.map(&:name).should == [:late_items]
      ensure
        Object.send(:remove_const, :LateItem)
      end
    end
  end
end
