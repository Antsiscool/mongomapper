# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Plugins
    module EmbeddedCallbacks
      extend ActiveSupport::Concern

      included do
        extend  ::ActiveModel::Callbacks

        define_model_callbacks :save, :create, :update, :destroy, :only => [:before, :after]
        define_model_callbacks :initialize, :find, :touch, :only => [:after]

        proxy_callbacks(
          :before => [:save, :create, :update, :destroy],
          :after  => [:save, :create, :update, :destroy, :touch]
        )

        @embedded_callbacks_status = nil
      end

      module ClassMethods
        def define_callbacks(*args)
          embedded_callbacks_on if @embedded_callbacks_status.nil?
          super
        end

        def embedded_callbacks_on
          @embedded_callbacks_status = true
        end

        def embedded_callbacks_off
          @embedded_callbacks_status = false
        end

        def embedded_callbacks_on?
          !!@embedded_callbacks_status
        end

        def embedded_callbacks_off?
          !@embedded_callbacks_status
        end

        def proxy_callbacks(definition)
          definition.each do |prefix, suffixes|
            suffixes.each do |suffix|
              callback = "%s_%s" % [prefix, suffix]

              class_eval <<-CALLBACK, __FILE__, __LINE__ + 1
                class << self
                  alias_method :__original_#{callback}, :#{callback}

                  def #{callback}(*args, **options, &block)
                    embedded_callbacks_on if @embedded_callbacks_status.nil?
                    __original_#{callback}(*args, **options, &block)
                  end
                end
              CALLBACK
            end
          end
        end
      end

      def run_callbacks(callback, *args, &block)
        docs = embedded_callback_docs
        return super if docs.empty?

        super(callback, *args) do
          run_embedded_callbacks(docs, callback, *args, &block)
        end
      end

    protected

      def embedded_callback_docs
        return [] unless self.class.embedded_callbacks_on?

        embedded_associations.flat_map do |association|
          Array(get_proxy(association).send(:load_target))
        end
      end

    private

      # Behaves as if each document's run_callbacks were nested inside the
      # previous one's, but loops so that stack depth doesn't grow with the
      # number of embedded documents.
      def run_embedded_callbacks(docs, callback, *args, &block)
        pending = docs.dup
        entered = []
        halted  = false

        while !halted && (doc = pending.pop)
          next unless doc.class.respond_to?("_#{callback}_callbacks")

          chain    = doc.class.public_send("_#{callback}_callbacks")
          children = doc.embedded_callback_docs

          unless chain.empty?
            sequence = compile_callback_chain(chain, args.first)

            # Around callbacks have to wrap everything that follows, so they do
            # need nesting. ActiveSupport 5.0 can't run the phases separately.
            unless sequence.respond_to?(:final?) && sequence.final?
              value = doc.run_callbacks(callback, *args) do
                run_embedded_callbacks(pending, callback, *args, &block)
              end
              return finish_embedded_callbacks(entered, value)
            end

            env = ActiveSupport::Callbacks::Filters::Environment.new(doc, false, nil)
            sequence.invoke_before(env)
            entered << [sequence, env]
            halted = env.halted
          end

          pending.concat(children)
        end

        value = !halted && (block ? block.call : true)
        finish_embedded_callbacks(entered, value)
      end

      def finish_embedded_callbacks(entered, value)
        entered.reverse_each do |sequence, env|
          env.value = value
          sequence.invoke_after(env)
        end
        value
      end

      # CallbackChain#compile takes the callback type from ActiveSupport 7.1.
      def compile_callback_chain(chain, type)
        chain.method(:compile).arity.zero? ? chain.compile : chain.compile(type)
      end
    end
  end
end
