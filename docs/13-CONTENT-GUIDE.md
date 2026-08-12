# 13 — Content Guide (for the Anjuman committee)

> **Who this is for:** committee members and volunteers who supply the words and pictures that go
> into the app. You do not need to know anything about computers to use it.
> **Status:** Authoritative for *what content is supplied and in what form*. How to operate the app is
> `14-ADMIN-GUIDE.md`. Field names and limits follow `04-DATA-MODEL.md` and `02-SPECIFICATION.md`.

---

## 1. How to use this guide

The app shows nothing the committee has not supplied. Every majlis, every noha, every photograph
comes from us. Find the section below for the thing you are adding, copy its template into WhatsApp
or a Word file or onto paper, fill in what you have, leave the rest blank, and give it to the admin
who enters content into the app.

Nothing has to be perfect first time; everything can be edited later. **It is far better to publish a
majlis with only its Urdu wording than to delay it a week waiting for a translation.**

---

## 2. The three language boxes

Every piece of writing in the app has three boxes: **English** (`en`), **Urdu** (`ur`, right to left)
and **Roman Urdu** (`urLatn` — Urdu written in English letters, left to right). A member picks one
language and sees that box.

**If a box is empty the app quietly shows another one.** Nobody ever sees a blank space:

| Reader's language | Sees, in this order |
|---|---|
| English | English → Roman Urdu → Urdu |
| Urdu | Urdu → Roman Urdu → English |
| Roman Urdu | Roman Urdu → English → Urdu |

### Do I have to fill in all three? No.

Only the **English box** is required, and only on a few fields (title, venue name, a person's name,
an announcement's words). Urdu and Roman Urdu can always be added later.

**The English box does not have to be a translation.** For a title or a name, English letters are
correct and complete:

- English: `Majlis-e-Shab-e-Ashur` · Urdu: `مجلسِ شبِ عاشور` · Roman Urdu: `Majlis-e-Shab-e-Ashur`

**Names are never translated — only re-written in another script.** "Maulana Sayyid Ali Naqi" and
`مولانا سید علی نقی` are one name in two scripts. The same applies to noha lyrics: Roman Urdu is the
**same poem in English letters**, never an English translation. The app is built so that no machine
can ever translate a noha.

**Honorifics are part of the name.** `(a.s.)`, `ﷺ`, `ؑ` — always included, never shortened away.

---

## 3. Majlis and event entries

Members open this app mainly to know what is on tonight and where. This is the most important content
we hold.

### 3.1 Template (copy this)

```
MAJLIS ENTRY
Title (En / Ur / Roman)  :   /   /
Occasion label           :   one from §3.4
Date · start · end       :        ·        ·          (an end time is required)
Hijri date               :
Speaker (En / Ur)        :   /
Venue name (En / Ur)     :   /
Google Maps link         :   optional
Description (En / Ur)    :   /
Photo? · Notification?   :   Yes / No  ·  Yes / No
```

### 3.2 The same template, filled in

```
MAJLIS ENTRY
Title (En / Ur / Roman)  : Majlis-e-Shab-e-Ashur / مجلسِ شبِ عاشور / Majlis-e-Shab-e-Ashur
Occasion label           : Shab-e-Ashur
Date · start · end       : 8 September 2026 · 11:00 PM · 4:00 AM
Hijri date               : 10 Muharram 1448
Speaker (En / Ur)        : Maulana Sayyid Ali Naqi / مولانا سید علی نقی
Venue name (En / Ur)     : Imambargah Gulzar E Qasimi, Chowk / امام بارگاہ گلزار قاسمی، چوک
Google Maps link         : https://maps.app.goo.gl/exampleGulzarQasmi
Description (En / Ur)    : Nightly majlis followed by nauha and matam until Fajr. / (blank)
Photo? · Notification?   : Yes — alam-1447.jpg  ·  Yes
```

### 3.3 The two things people get wrong about dates

**The night belongs to the *next* Hijri day.** The Islamic day begins at Maghrib, so a programme
starting at 11:00 PM on the evening whose daytime was 9 Muharram is **Shab-e-Ashur, 10 Muharram**.
Write the Hijri date you would announce from the minbar; the app accepts it exactly as given.

**Always give an end time.** The app keeps tonight's majlis at the top of Home until it actually
finishes, and cannot do that without one. An 11:00 PM to 4:00 AM programme is **one** entry, not two.

### 3.4 Occasion labels — use these exact spellings

Members search by occasion, and four spellings of one night break that search. Use one of these; if a
new one is genuinely needed, ask for it to be added to this table rather than typing your own.

| English / Roman Urdu | Urdu | Usually |
|---|---|---|
| Ayyam-e-Aza | ایامِ عزا | general, 1 Muharram – 8 Rabi-ul-Awwal |
| Majlis-e-Aza | مجلسِ عزا | general, any day |
| Mehndi-e-Qasim | مہندیِ قاسمؑ | 7 Muharram |
| Juloos-e-Alam | جلوسِ علم | 8 Muharram |
| Shab-e-Ashur | شبِ عاشور | night of 9 → 10 Muharram |
| Ashura | عاشورہ | 10 Muharram |
| Sham-e-Ghareeban | شامِ غریباں | evening of 10 Muharram (Islamically the 11th) |
| Soyem | سویم | 12 Muharram |
| Chehlum / Arbaeen | چہلم / اربعین | 20 Safar |
| Rehlat-e-Rasool ﷺ | رحلتِ رسول ﷺ | 28 Safar |
| Shahadat-e-Imam Hasan (a.s.) | شہادتِ امام حسنؑ | 28 Safar |
| Shahadat-e-Imam Raza (a.s.) | شہادتِ امام رضاؑ | 29 / 30 Safar |
| Chup Tazia | چپ تعزیہ | 8 Rabi-ul-Awwal |
| Shahadat-e-Imam Ali (a.s.) | شہادتِ امام علیؑ | 21 Ramzan |
| Salana Majlis | سالانہ مجلس | the Anjuman's annual majlis |

### 3.5 What makes a good majlis entry

- **The title says what it is, not how important it is.** `Majlis-e-Shab-e-Ashur` is right.
  `Grand mega majlis — don't miss!!` is wrong. This app is a mourning app, never an advertisement.
- **The venue is written the way a rickshaw driver would understand it** — imambargah name plus
  mohalla. `Chowk` on its own is not an address.
- **A Google Maps link is worth more than a paragraph of directions.** Open Maps, find the place, tap
  Share, copy, paste. If you cannot, leave it blank.
- **One spelling per speaker, kept forever.** Three spellings means search finds him once in three.
- **Two or three lines of description**: what will happen, and anything to bring or know.
- **A photograph is optional and usually unnecessary.** A stretched WhatsApp poster looks worse than
  no image at all.

**Limits the app enforces:** title 3–120 characters per language · venue up to 160 · speaker up to
120 · description up to 4,000 · programme at most 18 hours long · map link must start `https://`.

---

## 4. Noha entries

```
NOHA ENTRY
Title (En / Ur / Roman) :  /  /
Poet · Reciter · Tags   :   Mir Anees · Anjuman Gulzar E Qasimi · muharram, imam-hussain
URDU LYRICS             :   one line per line, blank line between stanzas
ROMAN URDU LYRICS       :   the same poem in English letters — NOT a translation
```

- **One line of the noha = one line in the box.** Press Enter at the end of each line; leave a blank
  line between stanzas. The app shows the lines exactly as typed, so no extra spaces for centring.
- **Type the text; never send a photograph or PDF screenshot of it.** Only real text can be searched
  or read aloud.
- **Roman Urdu is optional**, but if supplied it must match the Urdu **line for line**, so a reader
  who switches keeps their place. Without it the app hides the Roman toggle for that noha.
- **Never send an English translation.** There is no field for it and there never will be.
- Up to 20,000 characters — longer than any noha. Length is never the problem.

### Tags — use these words only

Lower case, hyphens, at most ten per noha. A tag invented on the spot is a tag nobody will search for.

| Group | Allowed tags |
|---|---|
| Occasion | `muharram` `safar` `ashura` `shab-e-ashur` `sham-e-ghareeban` `chehlum` `arbaeen` `rabi-ul-awwal` `ramzan` `ayyam-e-aza` |
| Personage | `imam-hussain` `imam-ali` `imam-hasan` `imam-sajjad` `imam-raza` `bibi-fatima` `bibi-zainab` `bibi-sakina` `hazrat-abbas` `ali-akbar` `ali-asghar` `qasim` `hurr` `ahlulbayt` `rasool-allah` |
| Form | `noha` `marsiya` `soz` `salam` `qasida` `matam` |

---

## 5. Announcements

A short notice: a route change, a timing change, a condolence, an appeal.

```
ANNOUNCEMENT
Title (En / Ur / Roman)          :  /  /
Message (En / Ur / Roman)        :  /  /
Importance                       :   Normal / Important / Urgent
Send a notification to everyone? :   Yes / No
```

- **Title: at most 120 characters** — it must make sense alone on a locked phone screen. **Message:
  under 500 characters** if a notification is being sent, so nothing is cut off.
- **"Urgent" only changes how it looks** — a red line beside it and a place at the top of Home. It
  makes no extra sound and overrides nobody's settings. Keep it for a real change of plan.
- **An announcement cannot be taken back once sent.** Read it twice; have a second person read it.

---

## 6. Gallery photographs and videos

```
PHOTO ALBUM
Album title (En / Ur / Roman) :  /  /
From which majlis             :   name or date
Number of photos · cover file :   ·
YouTube links (if any)        :
Captions                      :   file name -> caption
```

| Point | What to do |
|---|---|
| Format and size | JPG or PNG, **at least 1,600 pixels on the long side**, under 8 MB each. Bigger is fine — the app shrinks them. Do not compress them yourself |
| How to send | As **files / documents**, never as ordinary WhatsApp images (WhatsApp destroys quality) |
| Naming | `ashura-juloos-1447-01.jpg`, `-02.jpg` … so the order is obvious |
| How many | 20–40 good photographs beat 300 near-identical ones |

Videos are **never uploaded**. Put the video on YouTube and send the link; the app shows the YouTube
picture in the album and opens the YouTube app when a member taps it. Captions are optional, up to
200 characters, in any language, and say **who or what** — `Alam procession leaving the imambargah`,
not commentary.

### What not to upload — read this before every album

- **Screenshots of WhatsApp**, or photos with another app's watermark, sticker or date stamp burnt in.
- **Blurry, dark or accidental photographs.** If you would not print it, do not upload it.
- **Anything showing a phone number, address, ID card or bank detail.**
- **Images made by someone else** (news agencies, other anjumans, stock photos) without clear
  permission. Copyright applies to religious content too.
- **Images with words burnt into them.** A picture cannot be translated, so an Urdu-only poster image
  is invisible to an English reader. Put the words in the caption.
- **Photographs of anyone in distress, of injuries, or of a deceased person's face.**
- **Anything comparing sects, criticising another community, or political**, and **any photograph you
  do not have permission to publish** (see §8). This app is for azadari, nothing else.

---

## 7. Committee members, donation, About Us and contact

### 7.1 Committee member

```
COMMITTEE MEMBER
Name (En / Ur)          :  /
Designation (En / Ur)   :  /     e.g. Sadr, Naib Sadr, Secretary, Khazanchi
Phone · WhatsApp        :  +91 90000 00456  ·  blank if the same
Photograph file name    :  head and shoulders, at least 512 x 512
Position in the list    :  1, 2, 3 … protocol order, not alphabetical
Agreed to their number being shown?  :  Yes / No
```

- Ten digits for an Indian mobile; the app adds `+91` itself. A landline with STD code is fine, and a
  shared office number may be used by more than one person.
- **A committee entry is not an app account.** It creates no login and grants no admin powers.
- **Never publish a number without that person's agreement**, recorded in the minutes.

### 7.2 Donation

```
DONATION DETAILS
UPI ID · exact name on the account  :   anjumangulzarqasmi@examplebank · Anjuman Gulzar E Qasimi
Society / trust registration number :   e.g. UP/SOC/2024/00742
QR code image                       :   PNG, at least 800 x 800, plain white background
How the funds are used (En/Ur/Rom)  :  /  /
```

The exact legal name, the registration number and the sentence about how funds are used are
**compulsory in this app** — our own policy guardrail (`16 §C — Donations`), adopted to stay clearly
inside Play's tax-exempt-donations carve-out — and the form refuses to save without them.

- **Send a plain, unmodified QR image** — not a poster with the QR inside it, not a QR with the Alam
  in the middle, not a photograph of a printed QR.
- **The app never asks for an amount** and never opens a payment app by itself; the member scans or
  copies the UPI ID into their own bank app. That is our guardrail (`16 §C — Donations`), not a rule
  we have seen written down by a store; we keep it because it is what keeps the carve-out
  unarguable. And **donating unlocks nothing** — never write anything that suggests it does.

### 7.3 About Us and contact

```
ABOUT US
About the Anjuman (En / Ur / Roman) :  /  /    3–6 short paragraphs
Phone / WhatsApp / email / address  :  /  /  /
```

The About text says when the Anjuman was founded (2024), what it does, and where it is based. **The
contact number here is the one a waiting or rejected applicant will ring**, so it must be a number
somebody actually answers.

---

## 8. Photograph consent — and special care with children

This is not a formality. Indian data protection law (the DPDP Act) and our duty to members both
apply, and photographs of children are treated far more strictly than photographs of adults.

**Adults.** Ask before publishing a recognisable photograph; for a public juloos, an announcement on
the night ("photographs taken tonight may appear in the Anjuman app") is a reasonable minimum. Every
member ticks a box at registration saying whether they are willing to appear in gallery photographs —
**honour it**. **Take particular care with photographs of women**; where there is any doubt, ask
first. If anyone asks for a photograph to be removed, it comes down **the same day, without argument
and without asking why**.

**Children — anyone under 18.**

- **Get a parent's permission before publishing any photograph in which a child is recognisable.**
  Verbal permission from a parent present at the time is acceptable; write it down.
- **Never publish a child's name, school or any other detail** with their photograph. A caption reads
  `children performing matam`, never `Ali, age 9, of …`.
- **Prefer crowd shots, distance, or from behind.** Never a close-up of a child alone, and never a
  child in a private setting. **If you are unsure, leave it out** — there is always another photograph.

The app itself is an 18-and-over app and children cannot create accounts, which is exactly why our
handling of their photographs must be equally careful.

---

## 9. Common mistakes

| Mistake | Why it matters | Do this instead |
|---|---|---|
| Sending a photo of a handwritten notice | The words cannot be searched, translated or read aloud | Type the words into the template |
| Sending photographs as ordinary WhatsApp images | They arrive badly shrunk and look poor on a big phone | Send as **file / document** |
| Putting an English translation of a noha in the English box | Noha lyrics are never translated | Put the title in English letters |
| No end time on a night programme | The majlis leaves the home screen too early | Always give an end time |
| Inventing a tag or occasion label | Nobody will ever search for it | Use §3.4 and §4 |
| Hijri date taken from the daytime | Every night event shifts by a day | The night belongs to the **next** Hijri day |
| "Urgent" on ordinary news | Members switch notifications off and miss the real ones | Keep Urgent for real changes |
| QR code inside a poster | Some phones cannot scan it | Send the plain QR image |
| A child's close-up photograph | Legal and safeguarding risk | Crowd shots, with a parent's permission |
| "Don't miss!", "Grand", "Mega" | Wrong tone for a mourning app | State plainly what it is |

---

## 10. Handing content over

- **One item per message or folder.** Do not mix three majalis and an album together.
- **Text as text**, never a picture of text. **Photographs as files**, named in order.
- **Say plainly whether a notification should be sent** — the admin will not guess — and send it **a
  day ahead**, so there is time to check it and add the second language.

---

## Open questions

1. **The compulsory English box.** `02-SPECIFICATION.md` FR-272 blocks saving a title, venue,
   committee name, designation or announcement body while the English box is empty, so a genuinely
   Urdu-only entry is not possible today; a Roman-letter title satisfies it, which is what §2 advises.
   **Recommendation:** relax FR-272 to require *either* `en` *or* `urLatn` — both Latin script,
   readable by every member — leaving the fallback chain unchanged. Decide before content entry begins.
2. **Announcement importance levels.** `02-SPECIFICATION.md` §6.6 describes two (`normal` / `high`);
   `04-DATA-MODEL.md` §7.3 defines three, stored as `0` / `1` / `2`. This guide documents three.
   **Recommendation:** adopt three and correct §6.6 — committees do distinguish "please note" from
   "the route has changed tonight".
3. **Consent linkage for gallery photographs.** Nothing technically links a photograph to the consent
   of the people in it (`04-DATA-MODEL.md` open question 4). Until Phase 2 this is a human process.
   **Recommendation:** keep a written register of which albums were announced and photographed with
   permission.
4. **Custodian of the label and tag lists.** Without one named owner these lists will drift.
   **Recommendation:** the content secretary approves every addition, written into this file the same week.
