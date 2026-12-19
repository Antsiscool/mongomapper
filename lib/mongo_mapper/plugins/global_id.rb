# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Plugins
    module GlobalID
      include ::GlobalID::Identification
    end
  end
end
