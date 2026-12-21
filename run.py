import sys
import duckdb

con = duckdb.connect("zippto.duckdb")
sql = open(sys.argv[1], encoding="utf-8").read()
for statement in con.extract_statements(sql):
    con.execute(statement)

print(con.sql("SELECT * FROM dq_audit ORDER BY step"))