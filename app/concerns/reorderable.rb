# frozen_string_literal: true

module Reorderable
  extend(ActiveSupport::Concern)

  module ClassMethods
    # orders is { id => order }. Order is unique, so changed rows are moved out of the way
    # first, otherwise a swap collides with the row it's swapping with
    def apply_order!(orders)
      changed = where(id: orders.keys).reject { |record| record.order == orders[record.id] }
      transaction do
        where(id: changed.map(&:id)).update_all('"order" = -"order"')
        changed.each { |record| record.update_column(:order, orders[record.id]) }
      end
      changed.size
    end
  end
end
