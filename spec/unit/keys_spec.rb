# frozen_string_literal: true

require 'spec_helper'

module KeysSpec
  class Animal
    include MongoMapper::Document
    key :name, String
  end

  class Dog < Animal; end
  class Puppy < Dog; end

  class Unrelated
    include MongoMapper::Document
    key :name, String
  end
end

describe "Key" do
  context ".new with no id and _id of type integer" do
    it "should not error" do
      lambda {
        klass = Doc() do
          key :_id, Integer
        end
        # No sensible default id for integer, people better pass them in if they user this
        suppress_stderr { klass.new.id.should be_nil }
      }.should_not raise_error
    end
  end

  context ".key?(:symbol)" do
    it "should be true if document has key" do
      Address.key?(:city).should be_truthy
    end

    it "should be false if document does not have key" do
      Address.key?(:foo).should be_falsey
    end
  end

  context ".dealias_key" do
    let(:klass) do
      Doc do
        key :foo, String, :abbr => :f
        key :bar, String
      end
    end

    it "should return the abbreviation when the key has one" do
      klass.dealias_key(:foo).should == "f"
      klass.dealias_key("foo").should == "f"
    end

    it "should return the abbreviation when given the abbreviation" do
      klass.dealias_key(:f).should == "f"
    end

    it "should return the name when the key has no abbreviation" do
      klass.dealias_key(:bar).should == :bar
      klass.dealias_key("bar").should == "bar"
    end

    it "should return the name when the key is undefined" do
      klass.dealias_key(:missing).should == :missing
      klass.dealias_key("missing").should == "missing"
    end
  end

  context "#assign" do
    it "should raise a deprecation warning" do
      klass = Doc() do
        key :_id, Integer
      end
      doc = klass.new
      doc.should_receive(:warn).once
      doc.assign({:x => :y})
    end
  end

  # TODO: Are these methods deprecated?
  context "#embedded and #non_embedded_keys" do
    EmbeddableThingie = EDoc {
      key :whiz, String
    }

    let(:klass) do
      Doc do
        key :foo, String
        key :embeddable_thingie, EmbeddableThingie
      end
    end

    it "should get non-embeddable keys" do
      klass.new.non_embedded_keys.map(&:name).should =~ %w(_id foo)
    end

    it "should get embeddable keys" do
      klass.new.embedded_keys.map(&:name).should == %w(embeddable_thingie)
    end
  end

  context ".key?('string')" do
    it "should be true if document has key" do
      Address.key?('city').should be_truthy
    end

    it "should be false if document does not have key" do
      Address.key?('foo').should be_falsey
    end
  end

  context ".new (from database)" do
    before do
      @klass = Doc do
        key :user, Hash

        def user=(user)
          super(:id => user.id, :name => user.name)
        end
      end

      user_class = Struct.new(:id, :name)
      @klass.create(:user => user_class.new(1, 'John Nunemaker'))
    end

    it "should use []= for keys instead of public writer" do
      lambda {
        doc = @klass.first
        doc.user['id'].should   == 1
        doc.user['name'].should == 'John Nunemaker'
      }.should_not raise_error
    end
  end

  context ".load" do
    it "should return nil if argument is nil" do
      Doc().load(nil).should be_nil
    end

    context "with _type" do
      def load_type(type, klass = KeysSpec::Animal)
        klass.load('_type' => type, 'name' => 'Rex')
      end

      it "should instantiate the class itself" do
        load_type('KeysSpec::Animal').should be_instance_of(KeysSpec::Animal)
      end

      it "should instantiate a subclass" do
        doc = load_type('KeysSpec::Dog')
        doc.should be_instance_of(KeysSpec::Dog)
        doc.name.should == 'Rex'
      end

      it "should instantiate a deeper descendant" do
        load_type('KeysSpec::Puppy').should be_instance_of(KeysSpec::Puppy)
      end

      it "should fall back to self for a superclass" do
        load_type('KeysSpec::Animal', KeysSpec::Dog).should be_instance_of(KeysSpec::Dog)
      end

      it "should fall back to self for an unrelated document class" do
        doc = load_type('KeysSpec::Unrelated')
        doc.should be_instance_of(KeysSpec::Animal)
        doc.name.should == 'Rex'
      end

      ['Object', 'String', 'File', 'MongoMapper', 'Kernel', 'KeysSpec::Missing', 'not a constant', ''].each do |type|
        it "should fall back to self for #{type.inspect}" do
          load_type(type).should be_instance_of(KeysSpec::Animal)
        end
      end

      [nil, 123, {}, [], true].each do |type|
        it "should fall back to self for the non-String #{type.inspect}" do
          load_type(type).should be_instance_of(KeysSpec::Animal)
        end
      end
    end
  end

  context "with a private writer" do
    before do
      @klass = Doc do
        key :name, String
        attr_reader :calls

        def nickname=(value)
          self.name = value
        end

      private

        def secret=(value)
          (@calls ||= []) << value
        end
      end
    end

    it "should not invoke it through #attributes=" do
      doc = @klass.new
      doc.attributes = {:secret => 'x', :name => 'John'}
      doc.calls.should be_nil
      doc.name.should == 'John'
    end

    it "should not invoke it when loading from the database" do
      @klass.load('secret' => 'x').calls.should be_nil
    end

    it "should not invoke it through #update_attribute" do
      doc = @klass.new
      doc.should_not_receive(:save)
      lambda { doc.update_attribute(:secret, 'x') }.should raise_error(NoMethodError, /private method/)
      doc.calls.should be_nil
    end

    it "should still invoke public writers that are not keys" do
      doc = @klass.new
      doc.attributes = {:nickname => 'Johnny'}
      doc.name.should == 'Johnny'

      doc.update_attribute(:nickname, 'Jack').should be_truthy
      doc.reload.name.should == 'Jack'
    end
  end

  context "default values" do
    before do
      @klass = Doc do
        key :value, Integer, :default => 1
      end
    end

    it "should initialize default value" do
      @klass.new.value.should == 1
    end

    it "should allow overriding default value" do
      @klass.new(:value => 2).value.should == 2
    end

    it "should allow re-setting a value that is defaulted" do
      instance = @klass.new
      instance.value = 2
      instance.value.should == 2
      instance.value = nil
      instance.value.should == nil
    end

    context "for _id" do
      before do
        @klass.class_eval do
          key :_id, Integer, :default => lambda { 12345 }
        end
      end

      it "should work" do
        @klass.new._id.should == 12345
      end
    end
  end

  context "when loading from the database" do
    it "should not set default values for keys that already exist" do
      counter = 0
      instance = nil

      klass = Doc do
        key :value, Integer, :default => lambda { counter += 1 }
      end

      lambda { instance = klass.create }.should change { counter }.by(1)
      lambda {
        instance.reload.value.should == 1

        instance.value = 10
        instance.save

        instance.reload.value.should == 10
      }.should_not change { counter }
    end
  end

  context "with attributes key" do
    it "should raise an error" do
      lambda do
        klass = Doc do
          key :attributes, Hash
        end
      end.should raise_error("`attributes` is a reserved key name")
    end
  end

  describe "key lookups" do
    def read_lookups(klass)
      klass.keys
      klass.dynamic_keys
      klass.defined_keys
      klass.unaliased_keys
      klass.object_id_keys
    end

    it "should not write to the class when read" do
      document = Class.new { include MongoMapper::Document }
      embedded = Class.new { include MongoMapper::EmbeddedDocument }

      [document, Class.new(document), embedded, Class.new(embedded)].each do |klass|
        lambda { read_lookups(klass) }.should_not change {
          klass.instance_variables.map { |ivar| klass.instance_variable_get(ivar) }
        }
      end
    end

    it "should be updated when keys are added, replaced and removed" do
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

    it "should not include a subclass's keys in its parent" do
      parent = Doc()
      Class.new(parent) { key :only_child, String }

      parent.unaliased_keys.should_not have_key('only_child')
    end
  end
end # KeyTest
