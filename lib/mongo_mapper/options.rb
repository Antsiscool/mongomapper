# frozen_string_literal: true

module MongoMapper
  module Options
    # @api public
    def filter_attributes=(attributes)
      @parameter_filter = Utils.build_parameter_filter(attributes || [])
      @filter_attributes = attributes
    end

    # @api public
    def filter_attributes
      @filter_attributes || []
    end

    # Built when filter_attributes is assigned. nil until then, and always nil
    # before Rails 6.0.
    #
    # @api private
    attr_reader :parameter_filter
  end
end
