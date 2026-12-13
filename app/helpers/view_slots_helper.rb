# frozen_string_literal: true

module ViewSlotsHelper
  def render_slot(slot, **locals)
    safe_join(ViewSlots.partials_for(slot, CurrentUser.user).map { |partial| render(partial: partial, locals: locals) })
  end
end
