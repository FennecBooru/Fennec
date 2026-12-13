# frozen_string_literal: true

module PostFlagReasons
  def self.run!(user = User.system)
    [
      {
        name:                "uploading_guidelines",
        reason:              "Does not meet the \"uploading guidelines\":/help/uploading_guidelines",
        text:                "This post fails to meet the site's standards, be it for artistic worth, image quality, relevancy, or something else.\nKeep in mind that your personal preferences have no bearing on this. If you find the content of a post objectionable, simply \"blacklist\":/help/blacklisting it.",
        require_explanation: true,
      },
      {
        name:   "dnp_artist",
        reason: "A tag on this post is on the \"avoid posting list\":/static/avoid_posting",
        text:   "Certain artists and character owners have requested that their work is not to be published on this site, and were granted [[avoid_posting|Do Not Post]] status.\nSometimes, that status comes with conditions; see [[conditional_dnp]] for more information",
      },
      {
        name:   "pay_content",
        reason: "Paysite, commercial, or subscription content",
        text:   "We do not host paysite or commercial that is under 1 year old.",
      },
      {
        name:                "trace",
        reason:              "Trace of another artist's work",
        text:                "Images traced from other artists' artwork are not accepted on this site. Referencing from something is fine, but outright copying someone else's work is not.\nPlease, leave more information in the comments, or simply add the original artwork as the posts's parent if it's hosted on this site.",
        require_explanation: true,
      },
      {
        name:   "previously_deleted",
        reason: "Previously deleted",
        text:   "Posts usually get removed for a good reason, and reuploading of deleted content is not acceptable.\nPlease, leave more information in the comments, or simply add the original post as this post's parent.",
      },
      {
        name:   "real_porn",
        reason: "Real-life pornography",
        text:   "Posts featuring real-life pornography are not acceptable on this site.",
      },
      {
        name:                "corrupt",
        reason:              "File is either corrupted, broken, or otherwise does not work",
        text:                "Something about this post does not work quite right. This may be a broken video, or a corrupted image.\nEither way, in order to avoid confusion, please explain the situation in the comments.",
        require_explanation: true,
      },
      {
        name:           "inferior",
        reason:         "Inferior version/duplicate of post #%PARENT_ID%",
        text:           "A superior version of this post already exists on the site.\nThis may include images with better visual quality (larger, less compressed), but may also feature \"fixed\" versions, with visual mistakes accounted for by the artist.\nNote that edits and alternate versions do not fall under this category.",
        require_parent: true,
      },
      {
        name:                "stuck_in_progress",
        reason:              "Misused or stuck in-progress post",
        text:                "This post is marked in-progress, but appears abandoned, stalled, or is being used outside of its intended purpose.\nPlease explain the issue so a janitor can review it.",
        require_explanation: true,
      },
    ].each_with_index.map do |data, index|
      PostFlagReason.find_or_create_by!(name: data[:name]) do |reason|
        reason.assign_attributes(data.except(:name))
        reason.order = index + 1
        reason.creator = user.resolvable
      end
    end
  end
end
