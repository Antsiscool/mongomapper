# frozen_string_literal: true

module MongoMapper
  module Options
    def self.extended(base)
      super
      base.filter_attributes = []
    end

    # @api public
    def filter_attributes=(attributes)
      @filter_attributes = attributes || []
      @filter_attributes_snapshot = @filter_attributes.dup.freeze
      @parameter_filter = Utils.build_parameter_filter(@filter_attributes_snapshot)
    end

    # @api public
    attr_reader :filter_attributes

    # The filter built when filter_attributes was assigned, or a new one if
    # filter_attributes has been mutated in place since. nil when there is
    # nothing to filter with.
    #
    # @api private
    def parameter_filter
      return @parameter_filter if @filter_attributes_snapshot == @filter_attributes

      Utils.build_parameter_filter(@filter_attributes)
    end
  end
end
