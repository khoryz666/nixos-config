"""Template story. Copy it next to the project (not into the repo), then: pw make.py my_story.py --fast

One clip per role and moment, in the order things happen. Chores do the steps the audience already knows.
"""
import os
import re

from demokit import caption, click, show, title_card, type_in, wait  # noqa: F401

BASE = os.environ.get("APP_URL", "http://localhost:8080")
START_URL = BASE + "/login"
SIZE = {"width": 1600, "height": 900}  # phone: {"width": 412, "height": 860} with SCALE = 2
SCALE = 1
PASSWORD = os.environ.get("DEMO_PASS", "")


def login(page, email, home):
    page.goto(BASE + "/login")
    type_in(page, page.get_by_label("Email"), email, delay=35)
    type_in(page, page.get_by_label("Password"), PASSWORD, delay=35)
    click(page, page.get_by_role("button", name="Sign In"))
    page.wait_for_url(f"**{home}")
    # Wait for something the signed-in shell always has; "attached" because a phone menu hides it
    page.get_by_text("Sign Out").first.wait_for(state="attached")
    page.wait_for_load_state("networkidle")


def intro(page):
    title_card(page, "Product · What's new", "One order from start to finish, in time order.", hold=5)
    login(page, "clerk@example.com", "/clerk")
    caption(page, "The clerk opens the new <b>Orders</b> page.")
    click(page, page.get_by_role("link", name="Orders"))
    show(page, page.get_by_role("button", name="New Order"))
    caption(page, "New in this version: <b>New Order</b> fills in the customer by itself.")


def create_order_off_camera(page):
    login(page, "clerk@example.com", "/clerk")
    # ... the steps everyone already knows, as plain fast calls ...


def manager_sees_it(page):
    title_card(page, "Step 2 · Manager", "What the manager sees, and when.")
    login(page, "manager@example.com", "/manager")
    caption(page, "The order shows up here <b>as soon as</b> the clerk submits it.")


def run(rec):
    rec.clip("intro", intro)
    rec.chore(create_order_off_camera)
    rec.clip("manager", manager_sees_it)
    # A phone clip in the same video: rec.clip("phone", fn, size={"width": 412, "height": 860}, scale=2)
