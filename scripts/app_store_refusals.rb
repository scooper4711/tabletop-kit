# frozen_string_literal: true

# App Store Connect's answers to a refused request, for the tests.
module AppStoreRefusals
  # The answer of 2026-12-04 to an app's first submission, whose age rating, content rights and App Privacy weren't
  # set yet. Shortened to two of the 24 age rating answers it named, and with made-up ids.
  FIRST_SUBMISSION = <<~JSON
    {
      "errors" : [ {
        "id" : "1",
        "status" : "409",
        "code" : "STATE_ERROR.ENTITY_STATE_INVALID",
        "title" : "appStoreVersions with id 'version' is not in valid state.",
        "detail" : "This resource cannot be reviewed, please check associated errors to see why.",
        "meta" : {
          "associatedErrors" : {
            "/v1/apps/app" : [ {
              "id" : "2",
              "status" : "409",
              "code" : "ENTITY_ERROR.ATTRIBUTE.REQUIRED",
              "title" : "The provided entity is missing a required attribute",
              "detail" : "You must provide a value for the attribute 'contentRightsDeclaration' with this request",
              "source" : { "pointer" : "/data/attributes/contentRightsDeclaration" }
            } ],
            "/v1/ageRatingDeclarations/rating" : [ {
              "id" : "3",
              "status" : "409",
              "code" : "ENTITY_ERROR.ATTRIBUTE.REQUIRED",
              "title" : "The provided entity is missing a required attribute",
              "detail" : "You must provide a value for the attribute 'advertising' with this request",
              "source" : { "pointer" : "/data/attributes/advertising" }
            }, {
              "id" : "4",
              "status" : "409",
              "code" : "ENTITY_ERROR.ATTRIBUTE.REQUIRED",
              "title" : "The provided entity is missing a required attribute",
              "detail" : "You must provide a value for the attribute 'gambling' with this request",
              "source" : { "pointer" : "/data/attributes/gambling" }
            } ],
            "/v1/appDataUsages/" : [ {
              "id" : "5",
              "status" : "409",
              "code" : "STATE_ERROR.APP_DATA_USAGES_REQUIRED",
              "title" : "Answers to what data your app collects and how it's used are needed.",
              "detail" : "You must have published answers to your app's data usages."
            } ]
          }
        }
      } ]
    }
  JSON
end
