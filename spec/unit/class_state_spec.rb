# frozen_string_literal: true

require 'spec_helper'

# State held on model classes is set up when the class is defined. Reading it
# must not write to the class.
describe "Class-level state" do
  def state_of(klass)
    klass.instance_variables.map { |ivar| [ivar, klass.instance_variable_get(ivar)] }
  end

  def read_document_state(klass)
    klass.connection
    klass.database_name
    klass.database
    klass.collection_name
    klass.collection
    klass.safe?
    klass.scopes
    klass.default_scopes
    klass.single_collection_inherited?
    klass.query
    klass.where(:foo => 'bar').criteria_hash
    read_shared_state(klass)
  end

  def read_shared_state(klass)
    klass.plugins
    klass.keys
    klass.dynamic_keys
    klass.defined_keys
    klass.unaliased_keys
    klass.object_id_keys
    klass.associations
    klass.embedded_associations
  end

  it "is not written to by reading a document class" do
    klass = Class.new { include MongoMapper::Document }

    lambda { read_document_state(klass) }.should_not change { state_of(klass) }
  end

  it "is not written to by reading a document subclass" do
    parent = Doc('Parent') { default_scope :foo => 'bar' }
    klass  = Class.new(parent)

    lambda { read_document_state(klass) }.should_not change { state_of(klass) }
  end

  it "is not written to by reading an embedded document class" do
    klass = Class.new { include MongoMapper::EmbeddedDocument }

    lambda { read_shared_state(klass) }.should_not change { state_of(klass) }
    lambda { read_shared_state(Class.new(klass)) }.should_not raise_error
  end

  describe "keys" do
    it "updates the derived lookups when keys are added, replaced and removed" do
      klass = Doc() do
        key :title, String, :abbr => :t
        key :author_id, ObjectId
      end
      child = Class.new(klass)

      klass.unaliased_keys.keys.should =~ %w[_id title author_id _type]
      klass.object_id_keys.should =~ [:_id, :author_id]
      child.object_id_keys.should =~ [:_id, :author_id]

      klass.key :author_id, String
      klass.object_id_keys.should == [:_id]
      child.object_id_keys.should == [:_id]

      klass.key :extra, :__dynamic => true
      klass.dynamic_keys.keys.should == ['extra']
      klass.defined_keys.keys.should_not include('extra')

      klass.remove_key :title
      klass.unaliased_keys.should_not have_key('title')
      child.unaliased_keys.should_not have_key('title')
    end

    it "does not add a subclass's keys to its parent" do
      parent = Doc()
      Class.new(parent) { key :only_child, String }

      parent.unaliased_keys.should_not have_key('only_child')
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

  describe "default scopes" do
    it "are inherited when the parent defines one after the subclass exists" do
      parent = Doc()
      child  = Class.new(parent)
      child.default_scopes.should == []
      parent.default_scope :active => true

      child.default_scopes.should == parent.default_scopes
      child.query.criteria_hash[:active].should == true
    end

    it "cannot be changed through the reader" do
      lambda { Doc().default_scopes << {} }.should raise_error(/frozen/)
    end
  end

  describe "associations" do
    it "can refer to a class that is not defined yet" do
      klass = Doc() { many :class_state_late_items }
      klass.associations[:class_state_late_items].class_name.should == 'ClassStateLateItem'

      begin
        ClassStateLateItem = EDoc('ClassStateLateItem')
        klass.embedded_associations.map(&:name).should == [:class_state_late_items]
      ensure
        Object.send(:remove_const, :ClassStateLateItem)
      end
    end
  end

  if ActiveSupport.version >= Gem::Version.new("6.0")
    describe "filter_attributes" do
      it "applies a change made after values have been filtered" do
        original = MongoMapper.filter_attributes
        begin
          MongoMapper.filter_attributes = [:email]
          MongoMapper::Utils.filter_param('phone', '123').should == '123'
          MongoMapper.filter_attributes = [:phone]
          MongoMapper::Utils.filter_param('phone', '123').should == '[FILTERED]'
        ensure
          MongoMapper.filter_attributes = original
        end
      end
    end
  end
end
