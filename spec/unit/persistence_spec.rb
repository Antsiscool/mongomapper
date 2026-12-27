# frozen_string_literal: true

require 'spec_helper'

describe "Persistence" do
  it "should not write to the class when its settings are read" do
    parent = Class.new { include MongoMapper::Document }
    child  = Class.new(parent)

    [parent, child].each do |klass|
      lambda {
        klass.connection
        klass.database_name
        klass.database
        klass.collection_name
        klass.collection
        klass.single_collection_inherited?
      }.should_not change { klass.instance_variables.map { |ivar| klass.instance_variable_get(ivar) } }
    end
  end

  describe "connection" do
    let(:client) { MongoMapper.connection.with(:app_name => 'other') }

    it "follows MongoMapper.connection unless the class has its own" do
      parent = Doc()
      child  = Class.new(parent)
      parent.connection.should equal(MongoMapper.connection)
      child.connection.should equal(MongoMapper.connection)

      original = MongoMapper.connection
      begin
        MongoMapper.connection = client
        parent.connection.should equal(client)
        child.connection.should equal(client)
      ensure
        MongoMapper.connection = original
      end
    end

    it "passes a class's own connection to its subclasses" do
      parent = Doc()
      parent.connection(client)

      Class.new(parent).connection.should equal(client)
    end

    it "keeps a class's own connection when there is no global one", :without_connection do
      klass = Class.new { include MongoMapper::Document }
      own   = Object.new
      klass.connection(own)

      klass.connection.should equal(own)
      klass.connection.should equal(own)
    end
  end

  describe "collection name" do
    it "uses the name the class has when it is read" do
      klass = Class.new { include MongoMapper::Document }
      klass.collection_name
      def klass.to_s; 'Blog::Post' end

      klass.collection_name.should == 'blog.posts'
    end

    it "shares a default collection name with subclasses" do
      parent = Doc('Animal')
      child  = Class.new(parent)

      child.collection_name.should == 'animals'
      child.should be_single_collection_inherited
    end

    it "does not use single collection inheritance when collection_name is overridden" do
      parent = Doc('Animal') do
        def self.collection_name; "tenant_#{super}" end
      end

      Class.new(parent).should_not be_single_collection_inherited
    end
  end
end
