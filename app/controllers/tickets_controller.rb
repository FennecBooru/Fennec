# frozen_string_literal: true

class TicketsController < ApplicationController
  requires_feature(:tickets)
  respond_to(:html, :json)
  before_action(:block_apikey_authentication, only: %i[create])

  openapi("Search Tickets", "You only see your own, unless you're Moderator+.", login: true) do
    search(Ticket)
    returns([Ticket])
    errors(403)
  end
  def index
    @tickets = authorize(Ticket).html_includes(request, :creator, :accused, :claimant, :model)
                                .search_current(search_params(Ticket))
                                .paginate(params[:page], limit: params[:limit])
    respond_with(@tickets)
  end

  openapi("Get Ticket", login: true) do
    returns(Ticket)
    errors(403, 404)
  end
  def show
    @ticket = authorize(Ticket.find(params[:id]))
    @ticket_messages = @ticket.ticket_messages.includes(:creator)
    respond_with(@ticket)
  end

  def new
    authorize(Ticket)
    @ticket = Ticket.new_with_current(:creator, permitted_attributes(Ticket))
    if @ticket.model_type.present? && TicketType.names.exclude?(@ticket.model_type)
      return render_expected_error(404, "Invalid ticket type")
    end
    authorize(@ticket)
  end

  def create
    authorize(Ticket)
    @ticket = Ticket.new_with_current(:creator, permitted_attributes(Ticket))
    if @ticket.model_type.present? && TicketType.names.exclude?(@ticket.model_type)
      return render_expected_error(404, "Invalid ticket type")
    end
    authorize(@ticket)

    with_idempotency_token(Ticket) { @ticket.save }
    if @ticket.errors.none?
      notice("Ticket created")
      redirect_to(ticket_path(@ticket))
    else
      respond_with(@ticket)
    end
  end

  openapi("Edit Ticket", "You must be Moderator+. Claims the ticket, and redirects if someone else has claimed it, unless `force_claim` is set.") do
    param(:force_claim, :boolean)
    body(Ticket) do
      field(:message, :string, "A reply to the creator.")
      field(:record_type, :integer, "Marks the reported content with a warning, record, or ban.")
      field(:send_update_private_message, :boolean, "Lets the creator know even without a message.")
    end
    returns(204)
    returns(302, "When someone else has claimed it")
    errors(403, 404, 422)
  end
  def update
    @ticket = authorize(Ticket.find(params[:id]))
    @ticket_messages = @ticket.ticket_messages.includes(:creator)
    if @ticket.claimant_id.present? && @ticket.claimant_id != CurrentUser.user.id && !params[:force_claim].to_s.truthy?
      notice("Ticket has already been claimed by somebody else, submit again to force")
      redirect_to(ticket_path(@ticket, force_claim: "true"))
      return
    end

    ticket_params = permitted_attributes(@ticket)
    # A message is optional here - a moderator may just be changing the status, locking the
    # ticket, etc. without needing to leave a reply.
    message = ticket_params[:message].presence && TicketMessage.new(ticket: @ticket, creator: CurrentUser.user, body: ticket_params[:message], skip_reply_effects: true)

    if message&.invalid?
      @ticket.errors.add(:base, message.errors[:body].first || "Message is invalid")
    else
      with_idempotency_token(TicketMessage) do
        @ticket.transaction do
          if @ticket.warnable? && ticket_params[:record_type].present?
            @ticket.content.user_warned!(ticket_params[:record_type].to_i, CurrentUser.user)
          end

          @ticket.handler = CurrentUser.user
          @ticket.claimant = CurrentUser.user
          @ticket.update_with_current(:updater, ticket_params)
          message.save! if message && @ticket.errors.empty?
        end
        @ticket.errors.empty?
      end
    end

    @ticket.respond!(CurrentUser.user, message: message, force_private_message: ticket_params[:send_update_private_message].to_s.truthy?) if @ticket.errors.empty?

    respond_with(@ticket)
  end

  openapi("Claim Ticket", "You must be Moderator+.") do
    returns(302, "Redirects to the ticket, even for JSON")
    errors(403, 404)
  end
  def claim
    @ticket = authorize(Ticket.find(params[:id]))

    if @ticket.claimant.nil?
      @ticket.claim!(CurrentUser.user)
      redirect_to(ticket_path(@ticket))
      return
    end
    notice("Ticket already claimed")
    redirect_to(ticket_path(@ticket))
  end

  openapi("Unclaim Ticket", "You must be Moderator+.") do
    returns(302, "Redirects to the ticket, even for JSON")
    errors(403, 404)
  end
  def unclaim
    @ticket = authorize(Ticket.find(params[:id]))

    if @ticket.claimant.nil?
      notice("Ticket not claimed")
      redirect_to(ticket_path(@ticket))
      return
    elsif @ticket.claimant.id != CurrentUser.user.id
      notice("Ticket not claimed by you")
      redirect_to(ticket_path(@ticket))
      return
    elsif @ticket.approved? || @ticket.rejected?
      notice("Cannot unclaim approved/rejected ticket")
      redirect_to(ticket_path(@ticket))
      return
    end
    @ticket.unclaim!(CurrentUser.user)
    notrice("Claim removed")
    redirect_to(ticket_path(@ticket))
  end
end
