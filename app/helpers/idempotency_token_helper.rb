# frozen_string_literal: true

module IdempotencyTokenHelper
  def idempotency_token!(type)
    IdempotencyToken.create_with_current!(:user, resource_type: type).token
  end

  def idempotency_token_field(type)
    hidden_field_tag(:idempotency_token, idempotency_token!(type))
  end
end
