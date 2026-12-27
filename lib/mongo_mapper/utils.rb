# frozen_string_literal: true

module MongoMapper
  module Utils
    def self.get_safe_options(options)
      return {} unless options and options.key? :safe
      safe = options[:safe]
      safe = {:w => 1} if safe == true
      safe = {:w => 0} if safe == false
      safe = {:w => safe} if safe.is_a? Integer
      safe
    end

    # nil when there is nothing to filter, or before Rails 6.0, which added
    # ActiveSupport::ParameterFilter.
    def self.build_parameter_filter(attributes)
      return if attributes.empty? || ActiveSupport.version < Gem::Version.new("6.0")

      require "active_support/parameter_filter"
      ActiveSupport::ParameterFilter.new(attributes)
    end

    def self.filter_param(name, raw_value)
      filter = MongoMapper.parameter_filter
      filter ? filter.filter_param(name, raw_value) : raw_value
    end
  end
end
