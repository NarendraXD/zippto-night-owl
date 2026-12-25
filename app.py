import duckdb
import pandas as pd
import plotly.express as px
import streamlit as st

st.set_page_config(page_title="Zippto Night Owl", layout="wide")

COLORS = {"day": "#F4A261", "night": "#4C9BE8"}


@st.cache_data
def load():
    df = duckdb.sql("SELECT * FROM read_parquet('dashboard_data/orders_slim.parquet')").df()
    exp = pd.read_csv("dashboard_data/exp_weekly.csv")
    return df, exp


df, exp = load()

# ---------------- Sidebar filters ----------------
st.sidebar.header("Filters")
cities = st.sidebar.multiselect("City", sorted(df.city.unique()), default=sorted(df.city.unique()))
bands = st.sidebar.multiselect("Hour band", sorted(df.hour_band.unique()), default=sorted(df.hour_band.unique()))
weeks = st.sidebar.slider("Week since launch", 1, int(df.week.max()), (1, int(df.week.max())))
groups = st.sidebar.multiselect("Experiment group", sorted(df.exp_group.unique()), default=sorted(df.exp_group.unique()))

f = df[
    df.city.isin(cities) & df.hour_band.isin(bands) & df.exp_group.isin(groups)
    & df.week.between(weeks[0], weeks[1])
]

st.title("Zippto Night Owl: night delivery performance")
st.caption("Cleaned delivered orders since launch (28 Sep 2026). Night store cost is spread across night orders.")

if f.empty:
    st.warning("No orders match these filters.")
    st.stop()

# ---------------- KPIs ----------------
def kpis(d):
    per_cust = d.groupby("customer_id").size()
    return {
        "Orders": len(d),
        "GMV (Rs)": d.gmv.sum(),
        "AOV (Rs)": d.gmv.mean(),
        "Margin / order (Rs)": d.margin.mean(),
        "Repeat rate %": 100 * (per_cust >= 2).mean(),
        "On-time %": 100 * d.on_time.mean(),
    }

k = kpis(f)
cols = st.columns(6)
cols[0].metric("Orders", f"{k['Orders']:,}")
cols[1].metric("GMV", f"Rs {k['GMV (Rs)']/1e6:.2f}M")
cols[2].metric("AOV", f"Rs {k['AOV (Rs)']:.0f}")
cols[3].metric("Margin / order", f"Rs {k['Margin / order (Rs)']:.2f}")
cols[4].metric("Repeat rate", f"{k['Repeat rate %']:.1f}%")
cols[5].metric("On-time", f"{k['On-time %']:.1f}%")

tab1, tab2, tab3, tab4 = st.tabs(["Trend", "City x hour band", "Drill-down", "Experiment"])

# ---------------- Trend ----------------
with tab1:
    w = f.groupby(["week", "band"]).agg(
        orders=("order_id", "count"), margin=("margin", "mean"), aov=("gmv", "mean"),
        on_time=("on_time", "mean")).reset_index()
    c1, c2 = st.columns(2)
    c1.subheader("Orders per week")
    c1.plotly_chart(px.line(w, x="week", y="orders", color="band", markers=True,
                            color_discrete_map=COLORS), width="stretch")
    c2.subheader("Margin per order (Rs)")
    c2.plotly_chart(px.line(w, x="week", y="margin", color="band", markers=True,
                            color_discrete_map=COLORS), width="stretch")
    c1.subheader("AOV (Rs)")
    c1.plotly_chart(px.line(w, x="week", y="aov", color="band", markers=True,
                            color_discrete_map=COLORS), width="stretch")
    c2.subheader("On-time share")
    c2.plotly_chart(px.line(w, x="week", y="on_time", color="band", markers=True,
                            color_discrete_map=COLORS), width="stretch")

# ---------------- City x band ----------------
with tab2:
    t = f.groupby(["city", "hour_band"]).agg(
        orders=("order_id", "count"), gmv=("gmv", "sum"), aov=("gmv", "mean"),
        margin_per_order=("margin", "mean"), on_time_pct=("on_time", lambda s: 100 * s.mean())).round(2)
    st.dataframe(t, width="stretch")
    st.subheader("Margin per order: city x hour band")
    st.plotly_chart(px.bar(t.reset_index(), x="city", y="margin_per_order", color="hour_band",
                           barmode="group"), width="stretch")

# ---------------- Drill-down ----------------
with tab3:
    st.write("Pick a city to see its hours and stores.")
    city = st.selectbox("City", sorted(f.city.unique()))
    d = f[f.city == city]
    h = d.groupby("hr").agg(orders=("order_id", "count"), margin_per_order=("margin", "mean"))
    st.subheader(f"{city}: orders and margin by hour of day")
    a, b = st.columns(2)
    a.plotly_chart(px.bar(h.reset_index(), x="hr", y="orders"), width="stretch")
    b.plotly_chart(px.bar(h.reset_index(), x="hr", y="margin_per_order"), width="stretch")
    st.subheader(f"{city}: stores")
    s = d.groupby("store_id").agg(
        orders=("order_id", "count"), night_orders=("band", lambda x: (x == "night").sum()),
        gmv=("gmv", "sum"), margin_per_order=("margin", "mean"),
        on_time_pct=("on_time", lambda x: 100 * x.mean())).round(2)
    st.dataframe(s.sort_values("margin_per_order"), width="stretch")

# ---------------- Experiment ----------------
with tab4:
    st.subheader("Night orders per assigned user, by week")
    st.plotly_chart(px.line(exp, x="week", y=["free_per_user", "control_per_user"], markers=True,
                            color_discrete_sequence=["#F4A261", "#4C9BE8"]), width="stretch")
    st.subheader("Lift of free delivery over control (%)")
    st.plotly_chart(px.bar(exp, x="week", y="lift_pct"), width="stretch")
    st.caption("The lift fades from about +37% in week 1 to roughly 0% by week 8, "
               "which points to a novelty effect.")
    g = df[(df.band == "night")].groupby("exp_group").agg(
        night_orders=("order_id", "count"), margin_per_order=("margin", "mean"), aov=("gmv", "mean")).round(2)
    st.dataframe(g, width="stretch")