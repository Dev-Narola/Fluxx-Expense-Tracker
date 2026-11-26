"""Privacy policy and terms: public pages the app and the Play Store link to."""
import html
from email.utils import parseaddr

from fastapi import APIRouter, Request
from fastapi.responses import HTMLResponse

from app.core.config import settings
from app.core.limiter import limiter

router = APIRouter(tags=["Legal"])

_UPDATED = "26 November 2026"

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
<p>Flux is a personal finance app made by an independent developer and shared with friends and
family. This policy explains what the app collects, why, and what you can do about it.
Questions: {_contact()}.</p>

<h2>What Flux stores</h2>
<ul>
<li><b>Your account:</b> name, email address, phone number (if you add it), profile photo (if you
upload one), a hashed password or your Google sign-in, and a hashed PIN.</li>
<li><b>Your finances:</b> wallets, expenses, income, budgets, categories, subscriptions and notes
you enter, and bill photos you attach.</li>
<li><b>Borrow &amp; lend:</b> the name, phone number and optional photo of each person you add,
and the amounts you record with them.</li>
<li><b>Device:</b> a push notification token, and crash reports and app usage events
(Firebase Crashlytics and Analytics) that help fix problems.</li>
</ul>

<h2>Bank SMS</h2>
<p>If you allow it, the Play Store version of Flux reads bank and UPI messages on your phone to
suggest transactions. Personal messages and one-time passwords are skipped on the phone and
never sent. A bank message is sent to the Flux server only to be read; its text is not stored.
Only the transaction you choose to add is saved. The version shared as an APK file does not
read SMS at all.</p>

<h2>Phone contacts</h2>
<p>When you import contacts for borrow &amp; lend, only the names and numbers you pick are sent.
Your address book is never uploaded.</p>

<h2>Shared borrow &amp; lend</h2>
<p>If someone you have recorded entries with also uses Flux, and you choose to link them, that
person sees the entries between the two of you (amounts, dates, reasons and repayments) and can
change them. You see their name and a partly hidden email before linking. Either of you can
unlink at any time; each keeps a copy of the entries.</p>

<h2>Services that process data for Flux</h2>
<ul>
<li>MongoDB Atlas (database), Render (server hosting), Upstash (temporary data and scheduled jobs)</li>
<li>Cloudinary (photos), Google Cloud Vision (reading bills you scan)</li>
<li>Firebase (sign-in, push notifications, crash reports and analytics), Sentry (server errors)</li>
<li>Twilio (SMS to your borrow &amp; lend contacts), Brevo (sign-in codes by email)</li>
</ul>
<p>Flux does not sell your data, show ads, or share it for advertising.</p>

<h2>Security</h2>
<p>Data travels over HTTPS. Passwords and PINs are stored only as hashes. Data kept on your
phone is encrypted, and the app blocks screenshots of its screens.</p>

<h2 id="delete-account">Deleting your data</h2>
<p>In the app, open <b>Settings → Delete account</b>. This permanently deletes your account and
everything it holds (finances, contacts, photos, notifications) straight away. If you can't open
the app, email {_contact()} from your account's email address and it will be deleted within
30 days. People you shared a borrow &amp; lend ledger with keep their own copies.</p>

<h2>Children</h2>
<p>Flux is not meant for anyone under 18.</p>

<h2>Changes</h2>
<p>If this policy changes, the date above changes too, and important changes are shown in the app.</p>
""")


@router.get("/terms", response_class=HTMLResponse)
@limiter.exempt
async def terms_of_use(request: Request) -> HTMLResponse:
    return _page("Terms of Use", f"""
<p>By using Flux you agree to these terms. Questions: {_contact()}.</p>

<h2>The service</h2>
<p>Flux helps you record and understand your own spending, income and money lent or borrowed.
It is provided free, as is, by an independent developer, and may change or stop.</p>

<h2>Not financial advice</h2>
<p>Flux shows totals and charts from what you enter. It does not give financial, tax or legal
advice. Amounts read from bank SMS or bill photos are suggestions: check them before saving.</p>

<h2>Your account</h2>
<p>Keep your password and PIN private. You are responsible for what is done with your account.
Give accurate details, and don't use Flux for anything unlawful.</p>

<h2>People you add</h2>
<p>Only add people you actually deal with, and only send them messages about real amounts
between you. Flux can send them an SMS for you; you are responsible for those messages. If you
link a shared ledger, the other person can see and change the entries between you.</p>

<h2>Limits</h2>
<p>Flux is not a bank and does not hold or move money. Balances in Flux are records you keep and
can differ from your bank. To the extent the law allows, the developer is not liable for losses
from using the app, from data entered wrongly, or from the service being unavailable.</p>

<h2>Ending</h2>
<p>You can delete your account at any time from Settings. An account used to harm others may be
closed.</p>

<h2>Law</h2>
<p>These terms follow the laws of India.</p>
""")
