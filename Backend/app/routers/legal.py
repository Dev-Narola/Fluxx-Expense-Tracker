"""Privacy policy and terms: public pages the app and the Play Store link to."""
import html
from email.utils import parseaddr

from fastapi import APIRouter, Request
from fastapi.responses import HTMLResponse

from app.core.config import settings
from app.core.limiter import limiter

router = APIRouter(tags=["Legal"])

_UPDATED = "14 December 2026"
# Stored with each user's consent, so we know which version they agreed to.
POLICY_VERSION = "2026-12-14"

_PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} · Flux</title>
<style>
:root {{ color-scheme: light dark; --bg:#fafafa; --fg:#1c1c1c; --muted:#5c5c5c; --accent:#4d6a00; }}
@media (prefers-color-scheme: dark) {{ :root {{ --bg:#0d0d0d; --fg:#ececec; --muted:#a8a8a8; --accent:#c6f135; }} }}
body {{ margin:0; background:var(--bg); color:var(--fg); font:16px/1.6 system-ui, sans-serif; }}
main {{ max-width:720px; margin:0 auto; padding:32px 16px 64px; }}
h1 {{ font-size:1.8rem; margin:0 0 4px; }} h2 {{ font-size:1.15rem; margin:32px 0 8px; }}
p, li {{ color:var(--fg); }} .muted {{ color:var(--muted); }} a {{ color:var(--accent); }}
</style></head>
<body><main><h1>{title}</h1><p class="muted">Last updated {updated}</p>{body}</main></body></html>"""


def _contact() -> str:
    address = parseaddr(settings.EMAIL_FROM)[1]
    safe = html.escape(address)
    return f'<a href="mailto:{safe}">{safe}</a>'


def _page(title: str, body: str) -> HTMLResponse:
    return HTMLResponse(_PAGE.format(title=title, updated=_UPDATED, body=body))


@router.get("/privacy", response_class=HTMLResponse)
@limiter.exempt
async def privacy_policy(request: Request) -> HTMLResponse:
    return _page("Privacy Policy", f"""
<p>Flux is a personal finance app made by an independent developer. This policy explains what
Flux collects, why, who it is shared with, how long it is kept, and the rights you have under the
laws that protect your data, including India's Digital Personal Data Protection Act 2023 (DPDP),
the EU and UK General Data Protection Regulation (GDPR), and the California Consumer Privacy Act
(CCPA/CPRA). Policy version {POLICY_VERSION}.</p>

<h2>Who is responsible</h2>
<p>The developer of Flux decides how your data is used (the "data fiduciary" under DPDP and the
"controller" under GDPR). Contact and grievance officer: {_contact()}. We reply within 7 days and
resolve complaints within 30 days.</p>

<h2>What Flux collects and why</h2>
<ul>
<li><b>Your account</b>: name, email, phone number (optional), profile photo (optional), country,
currency, time zone, a hashed password or your Google sign-in, and a hashed PIN. Used to run your
account and keep it secure.</li>
<li><b>Your finances</b>: wallets, expenses, income, budgets, categories, subscriptions, notes and
bill photos you add. Used only to show you your own money.</li>
<li><b>Bank SMS</b> (only if you allow it): see below.</li>
<li><b>Bank statements you import</b>: the file is read to list its transactions for you to
review, then discarded. A statement's password is used once to open it and never stored. Only
the lines you choose to add are saved.</li>
<li><b>Bill photos</b>: stored with the expense. If you ask Flux to read one, Google Cloud Vision
reads its text.</li>
<li><b>People you add to borrow &amp; lend</b>: their name, phone number, optional photo and the
amounts you record. You add them; you should only add people you really deal with.</li>
<li><b>Contacts</b> (only if you allow it): when you import contacts, only the names and numbers
you pick are sent. Your address book is never uploaded.</li>
<li><b>Device and usage</b>: a push notification token; crash reports and app usage events
(Firebase Crashlytics and Analytics). You can turn crash reports and usage data off in
<b>Settings → Privacy</b>. Flux does not use the advertising ID.</li>
<li><b>Flux Pro purchases</b>: Google Play takes the payment. Flux receives only the purchase
token, the plan and its renewal date, never your card or bank details.</li>
<li><b>Security records</b>: your IP address and the action (sign-in, PIN change, data export),
to detect and stop misuse of your account. Kept for one year, as Indian law requires, then
deleted automatically.</li>
</ul>

<h2>Bank SMS</h2>
<p>If you allow it, Flux reads bank and UPI messages on your phone to suggest transactions. Flux
explains this and asks before Android's permission prompt. Personal messages and one-time
passwords are skipped on the phone and never sent. A bank message is sent to the Flux server only
to be read, and its text is not stored. Only the transaction you choose to add is saved. SMS data
is never sold, never used for advertising, lending or credit decisions, and never shared. Turn it
off at any time in <b>Settings → Privacy → Read bank SMS</b> or by removing the SMS permission in
your phone's settings.</p>

<h2>Legal bases (GDPR) and consent (DPDP)</h2>
<ul>
<li><b>To provide the service you asked for</b> (contract): your account, finances, borrow &amp;
lend, statements and bill photos.</li>
<li><b>Your consent</b>: bank SMS, contacts, crash reports and usage data, and this policy when
you sign up. You can withdraw consent as easily as you gave it, in the app or by email; it doesn't
affect what was done before.</li>
<li><b>Legitimate interests</b>: keeping accounts secure and preventing abuse.</li>
<li><b>Legal obligations</b>: answering lawful requests from authorities.</li>
</ul>

<h2>Who your data is shared with</h2>
<p>Only with services that run Flux for us, under their data-processing terms:</p>
<ul>
<li>MongoDB Atlas (database), Render (server hosting), Upstash (temporary data, scheduled jobs)</li>
<li>Cloudinary (photos), Google Cloud Vision (reading bills you scan)</li>
<li>Firebase / Google (sign-in, push notifications, crash reports, analytics), Google Play (Flux Pro payments), Sentry (server errors)</li>
<li>Twilio (SMS to your borrow &amp; lend contacts), Brevo (sign-in codes by email)</li>
</ul>
<p>Also: a person you link a shared borrow &amp; lend ledger with sees the entries between the
two of you; a person you text through Flux receives that message; and authorities, only when
the law requires it. Flux does not sell your personal information, does not "share" it for
cross-context behavioural advertising (CCPA), and shows no ads.</p>

<h2>Where data is processed</h2>
<p>These providers may store or process data outside your country, for example in the United
States, the European Union, Singapore or India. They protect it under their data-processing
terms, including the EU Standard Contractual Clauses where GDPR applies. Flux does not transfer
data to any country restricted by the Government of India.</p>

<h2>How long data is kept</h2>
<p>Your account data is kept until you delete it. Deleting your account removes it from Flux's
database straight away; copies in providers' logs and backups expire within 30 days. Statement
files and SMS text are never kept. Security records (which action was taken, when, and from which
IP address) are kept for one year, also after an account is deleted, then removed automatically.</p>

<h2>Your rights</h2>
<ul>
<li><b>See and take a copy</b> of your data: <b>Settings → Export data</b>.</li>
<li><b>Correct it</b>: edit anything in the app, or email us.</li>
<li><b id="delete-account">Delete it</b>: <b>Settings → Delete account</b> deletes your account and
everything it holds (finances, contacts, photos, notifications) straight away. If you can't open
the app, email {_contact()} from your account's email address and it will be deleted within 30
days. People you shared a borrow &amp; lend ledger with keep their own copies.</li>
<li><b>Withdraw consent</b> for bank SMS, contacts, crash reports and usage data, in the app.</li>
<li><b>India (DPDP)</b>: you may also nominate someone to use these rights if you die or can't, by
emailing us; and if we don't resolve a complaint, you can go to the Data Protection Board of India.</li>
<li><b>EU and UK (GDPR)</b>: you may also ask us to restrict or stop processing, receive your data
in a portable format (the export is CSV/Excel/PDF), and complain to your data protection authority.</li>
<li><b>California (CCPA/CPRA)</b>: in the last 12 months Flux collected identifiers (name, email,
phone, device token), customer records and financial information you entered, commercial
information (Flux Pro purchases), app activity, and sensitive information (account login, and the
contents of bank SMS you let it read), from you and your device, for the purposes above. You have
the right to know, delete and correct it, and not to be treated differently for using these
rights. Flux uses sensitive information only to provide the service, and does not sell or share it.
An authorised agent can make a request for you with your written permission.</li>
<li><b>Elsewhere</b> (for example Canada, Australia, Brazil, Singapore, the UAE): email us to use the
rights your local law gives you.</li>
</ul>
<p>To use any right, use the app or email {_contact()}. We may ask you to confirm it's your account.
There is no charge.</p>

<h2>Security</h2>
<p>Data travels over HTTPS with pinned certificates. Passwords and PINs are stored only as hashes.
Data kept on your phone is encrypted, the app blocks screenshots, and it won't run on rooted
phones. If a breach affects your data, we will tell you and the authorities as the law requires
(under GDPR, within 72 hours of finding out).</p>

<h2>Children</h2>
<p>Flux is only for people aged 18 or over. If we learn that a child's data was collected, we
delete it.</p>

<h2>No automated decisions</h2>
<p>Flux doesn't make decisions about you that have legal or similar effects, and doesn't score
your credit. Category suggestions and spending insights are only suggestions to you.</p>

<h2>Changes</h2>
<p>If this policy changes, its version and date above change too. Important changes are shown in
the app before they take effect, and where the law needs it we ask for your consent again.</p>
""")


@router.get("/terms", response_class=HTMLResponse)
@limiter.exempt
async def terms_of_use(request: Request) -> HTMLResponse:
    return _page("Terms of Use", f"""
<p>By creating an account or using Flux you agree to these terms. Questions: {_contact()}.</p>

<h2>Who can use Flux</h2>
<p>You must be 18 or over and able to agree to these terms where you live.</p>

<h2>The service</h2>
<p>Flux helps you record and understand your own spending, income and money lent or borrowed.
It is provided by an independent developer, as is, and features may change.</p>

<h2>Free plan and Flux Pro</h2>
<ul>
<li>Every feature is available on the free plan. The two that cost money to run, SMS sent by
Flux and reading bill photos, come with a monthly allowance shown in the app. You can always
send the same SMS from your own phone and add bills by hand.</li>
<li>Flux Pro removes those allowances. It's a subscription sold through Google Play at the price
shown before you buy, renews automatically, and can be cancelled at any time in the Play Store
(Payments &amp; subscriptions). Cancelling keeps Pro until the end of the period you paid for.</li>
<li>Payments, refunds and taxes are handled by Google Play under its terms. Where the law gives
you a right to cancel or a refund, it still applies.</li>
<li>If allowances or prices change, you'll be told in the app before the change applies to you.</li>
</ul>

<h2>Not financial advice, and not a bank</h2>
<p>Flux shows totals and charts from what you enter. It does not give financial, tax, investment
or legal advice. Amounts read from bank SMS, statements or bill photos are suggestions: check
them before saving. Flux is not a bank, payment service or lender. It does not hold, move or lend
money, and balances in Flux are records you keep that can differ from your bank's.</p>

<h2>Your account</h2>
<p>Keep your password and PIN private. You are responsible for what is done with your account.
Give accurate details, and don't use Flux for anything unlawful, to harass anyone, or to try to
break or overload the service.</p>

<h2>People you add and messages you send</h2>
<p>Only add people you actually deal with, and only send them messages about real amounts between
you. Messages Flux sends for you are sent on your instruction, and you are responsible for them
and for having a genuine reason to contact the person, as local laws on text messages require
(for example India's TRAI rules and the US Telephone Consumer Protection Act). If you link a
shared ledger, the other person can see and change the entries between you.</p>

<h2>Limits</h2>
<p>To the extent the law allows, the developer is not liable for losses from using the app, from
data entered wrongly, or from the service being unavailable. Nothing in these terms removes rights
that consumer law in your country says can't be removed.</p>

<h2>Ending</h2>
<p>You can delete your account at any time from Settings. An account used to break these terms
or harm others may be suspended or closed.</p>

<h2>Law</h2>
<p>These terms follow the laws of India. If you live in the EU, the UK or another country whose
consumer law protects you more, those protections still apply, and you can bring a claim where
you live.</p>
""")
