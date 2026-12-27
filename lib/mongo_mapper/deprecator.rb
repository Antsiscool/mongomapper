# frozen_string_literal: true

module MongoMapper
  @deprecator = ActiveSupport::Deprecation.new("1.0", "mongo_mapper")

  class << self
    attr_reader :deprecator # :nodoc:
  end
end
