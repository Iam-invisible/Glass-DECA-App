//
//  PrivacyPolicy.swift
//  LCVI DECA Study App
//
//  Native privacy notice. Keep it in sync with the hosted copy and bump
//  `version` after any material change.
//

import Foundation

enum PrivacyPolicy {
    /// The one wording of this, wherever it is shown.
    static let nonAffiliation = "Glass is an independent study aid. It is not affiliated with, endorsed by, or sponsored by DECA Inc. or DECA Ontario."


    /// Bump on any material change. Acceptance is stored against this, so a
    /// bump re-prompts everyone.
    /// 2: discloses the optional AI coach download from Hugging Face and what
    /// an emailed content report shares, both of which version 1 left out.
    /// 3: the microphone, for recording a practice, and what a shared exam code
    /// or result holds.
    static let version = 3

    static let lastUpdated = "30 December 2026"
    static let contactEmail = "invisibledeveloper0@gmail.com"

    /// Public copy used by App Store Connect and for sharing outside the app.
    static let hostedURL = URL(string: "https://iam-invisible.github.io/Glass-DECA-App/")!

    /// The one-screen summary shown above the full notice on the consent gate.
    /// Written to be the part a student actually reads.
    static let summary: [String] = [
        "Everything you do in Glass stays on your phone. Your answers, progress, notes and settings are never sent anywhere.",
        "There is no account, no sign-in, and no way for us to identify you. We collect nothing, so there is nothing for us to lose, sell or hand over.",
        "There are no analytics, no advertising and no tracking of any kind in this app.",
        "AI coaching, where your device supports it, runs entirely on your device. Your writing is never uploaded.",
        "Glass uses the microphone only while you record yourself practising. The recording stays on your phone and you can delete it at any time.",
        "Glass only uses the internet if you choose to download the optional AI coach. Hugging Face, which hosts that file, sees your phone's network address as any website would. Nothing about you is sent with the request."
    ]

    struct Section: Identifiable {
        let id: Int
        let title: String
        let blocks: [Block]
    }

    enum Block {
        case paragraph(String)
        case bullets([String])
    }

    static let sections: [Section] = [
        Section(id: 1, title: "What information do we collect?", blocks: [
            .paragraph("We do not collect any personal information through the app."),
            .paragraph("Glass never asks for your name, email address, phone number, mailing address, date of birth or any other detail that could identify you. There is no account to create and no sign-in."),
            .paragraph("The app stores the following on your own device, and only on your own device:"),
            .bullets([
                "Your chosen cluster and competitive event",
                "Your daily goals and reminder preferences",
                "Your answers, practice history, mistakes and progress",
                "Any study material you write or import yourself",
                "Recordings of your voice, if you choose to record yourself practising",
                "Display preferences such as theme, sound and haptics"
            ]),
            .paragraph("None of this is transmitted to us or to anyone else. We have no server and no way to see it."),
            .paragraph("Recording is optional. Your phone asks for your permission the first time, and Glass uses the microphone only between the moment you press record and the moment the recording stops. If you ask how you spoke, your phone turns that recording into words to work out your pace and the topics you mentioned. Glass requires this to happen on the phone itself, so the sound is not sent to Apple or anyone else. The words are kept with the recording and deleted with it. Recordings are left out of the backups Glass makes and of your phone's own backups."),
            .paragraph("The only time we receive anything is when you choose to email us, including a report about a question sent from inside the app. We then see your email address and what the message contains, and we use them only to reply and to correct the content."),
            .paragraph("We do not process sensitive information, and we do not collect any information from third parties.")
        ]),

        Section(id: 2, title: "How do we process your information?", blocks: [
            .paragraph("Because we do not collect your information, we do not process it."),
            .paragraph("Glass uses the data listed above on your device to track your progress, schedule your reminders and show your statistics. It is never sent to us. It leaves your device only when you choose to export or share it.")
        ]),

        Section(id: 3, title: "What legal bases do we rely on?", blocks: [
            .paragraph("Legal bases such as consent, contract or legitimate interest apply to the processing of personal information. As we do not collect or process any personal information, none is relied upon."),
            .paragraph("If you are in the European Economic Area, the United Kingdom, Switzerland or Canada, this means there is no processing of your personal data to consent to, object to, or withdraw consent from.")
        ]),

        Section(id: 4, title: "When and with whom do we share your information?", blocks: [
            .paragraph("We never share your information, because we never receive it."),
            .paragraph("There are no service providers, analytics companies, advertisers, or data brokers involved in this app. Apart from the optional download below, no third party receives anything about you or your use of Glass."),
            .paragraph("If your phone cannot run Apple Intelligence, Settings offers an optional local AI coach, which is a model file of about 800 MB. It is downloaded only if you ask for it, and only over Wi-Fi. The file comes from Hugging Face (huggingface.co), which, like any website, sees your device's network address when it sends the file. Glass sends nothing else with the request, and the coach runs offline once it is installed."),
            .paragraph("You can send a friend the code for a practice exam, or a picture of your result. The code only says which questions to use, and holds nothing about you. The picture shows your score. Your phone sends either one through the app you pick, and we never see it.")
        ]),

        Section(id: 5, title: "Do we offer AI-based features?", blocks: [
            .paragraph("Yes. Where your device supports it, Glass can generate written coaching and explanations on your practice work."),
            .paragraph("All of this runs entirely on your own device. Your questions, answers, roleplay transcripts and notes are never sent to us, to any AI provider, or to any other third party, and are never used to train any model."),
            .paragraph("The optional local AI coach described in section 4 is downloaded once and then runs on your device in the same way."),
            .paragraph("These features are optional and can be switched off in Settings. Where a device cannot run them, the app shows written guidance instead and every feature remains usable."),
            .paragraph("AI-generated feedback is intended as study practice and may contain errors. Correct answers shown in the app always come from the app's own study material, never from an AI model.")
        ]),

        Section(id: 6, title: "How long do we keep your information?", blocks: [
            .paragraph("We keep nothing, because we receive nothing."),
            .paragraph("The data on your device stays there for as long as you keep the app installed. Deleting Glass removes all of it. You can also erase your progress at any time from Settings."),
            .paragraph("Glass keeps your last \(RecordingStore.limit) recordings and deletes an older one when you make a new one. You can delete any of them yourself at any time.")
        ]),

        Section(id: 7, title: "What are your privacy rights?", blocks: [
            .paragraph("Privacy laws may let you access, correct, delete or receive a copy of personal information held by a company. We hold no information about you, so we have nothing to access, correct, delete or provide."),
            .paragraph("You have complete and direct control over everything the app stores. You can view it, change it, export it, or delete it at any time from within the app, without asking us and without telling us."),
            .paragraph("If you are in the United Kingdom or the European Economic Area and you are unhappy with how we have handled your privacy, you may contact us at the address below, and you also have the right to complain to your national data protection authority.")
        ]),

        Section(id: 8, title: "Controls for do-not-track features", blocks: [
            .paragraph("Glass does not track you across apps or websites, and contains no technology capable of doing so. There is therefore nothing for a Do-Not-Track signal to disable.")
        ]),

        Section(id: 9, title: "Do residents of the United States have specific rights?", blocks: [
            .paragraph("Residents of several US states have rights to know about, access, correct, delete and opt out of the sale or sharing of their personal information."),
            .paragraph("We have not collected personal information in the past twelve months. This includes identifiers, commercial information, biometric or location data, internet activity, education records and inferences drawn from those categories."),
            .paragraph("We have never sold or shared personal information, and we will not do so in future.")
        ]),

        Section(id: 10, title: "Do we make updates to this notice?", blocks: [
            .paragraph("Yes. We may update this notice to stay accurate and to comply with relevant laws. The date at the top shows when it last changed."),
            .paragraph("If we make a material change, the app will ask you to review and accept the updated notice the next time you open it.")
        ]),

        Section(id: 11, title: "How can you contact us?", blocks: [
            .paragraph("If you have questions or concerns about this notice, or about privacy in Glass, you can email us at \(contactEmail)."),
            .paragraph("Because we hold no information about you, we cannot look up an account or identify you from an email. Please describe your question directly."),
            .paragraph("Reporting a question, roleplay or prompt from inside the app opens your email app with a message addressed to us. It holds the item's reference and text. Nothing is sent unless you send it yourself.")
        ]),

        Section(id: 12, title: "About DECA", blocks: [
            .paragraph(nonAffiliation),
            .paragraph("All questions, scenarios and event information in the app are original material created for study purposes, and are not official DECA examination content. Competitive event details are provided in good faith and should be confirmed against current DECA Ontario guidelines.")
        ])
    ]
}
