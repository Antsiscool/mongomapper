# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Plugins
    module Persistence
      extend ActiveSupport::Concern

      included do
        @connection      = nil
        @database_name   = nil
        @collection_name = nil
      end

      module ClassMethods
        def inherited(subclass)
          unless subclass.embeddable?
            # Pass on only a connection set on this class. Subclasses without
            # one follow MongoMapper.connection, the same as this class does.
            subclass.instance_variable_set(:@connection, @connection)
            subclass.set_database_name(database_name)
            subclass.set_collection_name(collection_name) unless subclass.explicit_collection_defined?
          end
          super
        end

        def connection(mongo_connection=nil)
          assert_supported
          @connection = mongo_connection if mongo_connection
          @connection || (MongoMapper.connection if MongoMapper.connection?)
        end

        def set_database_name(name)
          assert_supported
          @database_name = name
        end

        def database_name
          assert_supported
          @database_name
        end

        def database
          assert_supported
          if database_name.nil?
            MongoMapper.database
          else
            connection.use(database_name).database
          end
        end

        def set_collection_name(name)
          assert_supported
          @collection_name = name
        end

        def collection_name
          assert_supported
          stored_or_default_collection_name
        end

        def collection
          assert_supported
          database.collection(collection_name, collection_options)
        end

        def collection_options
          {}
        end

      private

        # The default is not stored: the class may be anonymous, or not have
        # its own to_s yet, when this is first called.
        def stored_or_default_collection_name
          @collection_name || self.to_s.tableize.gsub(/\//, '.')
        end

        def assert_supported
          if embeddable?
            raise MongoMapper::NotSupported.new('This is not supported for embeddable documents at this time.')
          end
        end
      end

      def collection
        _root_document.class.collection
      end

      def database
        _root_document.class.database
      end
    end
  end
end
