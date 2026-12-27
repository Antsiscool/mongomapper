# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Plugins
    module Associations
      class Base
        attr_reader :name, :options, :query_options, :foreign_key, :ivar, :class_name

        # Options that should not be considered MongoDB query options/criteria
        AssociationOptions = [:as, :class, :class_name, :dependent, :extend, :foreign_key, :in, :from, :polymorphic, :autosave, :touch, :counter_cache, :ordered].freeze

        def initialize(name, options={}, &extension)
          @name, @options, @query_options, @original_options = name.to_sym, {}, {}, options
          options.symbolize_keys!
          options[:extend] = modularized_extensions(extension, options[:extend])
          separate_options_and_conditions
          @foreign_key = (options[:foreign_key] || "#{name}_id").freeze
          @ivar = "@_#{name}".freeze
          @class_name = @options[:class_name] || default_class_name
        end

        # Resolved on first use: the associated class may not be defined yet
        # when the association is.
        def klass
          @klass ||= options[:class] || class_name.constantize
        end

        def polymorphic?
          !!@options[:polymorphic]
        end

        def as?
          !in_foreign_array? && !!@options[:as]
        end

        def in_array?
          !!@options[:in]
        end

        def in_foreign_array?
          !!@options[:from]
        end

        def embeddable?
          klass.embeddable?
        end

        def touch?
          !!@options[:touch]
        end

        def counter_cache?
          !!@options[:counter_cache]
        end

        def ordered?
          !!@options[:ordered]
        end

        def type_key_name
          "_type"
        end

        def as
          @options[:as] || self.name
        end

        def proxy_class
          raise NotImplementedError
        end

        def autosave?
          raise NotImplementedError
        end

        def setup(model)
        end

      private

        def default_class_name
          name.to_s.camelize
        end

        def separate_options_and_conditions
          @original_options.each_pair do |key, value|
            if AssociationOptions.include?(key)
              @options[key] = value
            else
              @query_options[key] = value
            end
          end
        end

        def modularized_extensions(*extensions)
          extensions.flatten.compact.map do |extension|
            Proc === extension ? Module.new(&extension) : extension
          end
        end
      end
    end
  end
end
