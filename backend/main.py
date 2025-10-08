from fastapi import FastAPI
import pyodbc

app = FastAPI()

# Configuración de conexión (cambia estos valores)
DB_SERVER = "localhost"
DB_NAME = "tu_basedatos" 
DB_USER = "tu_usuario"
DB_PASSWORD = "tu_contraseña"

def conectar_db():
    conn_str = (
        f"DRIVER={{ODBC Driver 17 for SQL Server}};"
        f"SERVER={DB_SERVER};"
        f"DATABASE={DB_NAME};"
        f"UID={DB_USER};"
        f"PWD={DB_PASSWORD}"
    )
    return pyodbc.connect(conn_str)

@app.get("/")
def inicio():
    return {"mensaje": "Backend funcionando"}

@app.get("/usuarios")
def obtener_usuarios():
    conn = conectar_db()
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM usuarios")
    resultados = cursor.fetchall()
    conn.close()
    
    usuarios = []
    for row in resultados:
        usuarios.append({
            "id": row[0],
            "nombre": row[1],
            "email": row[2]
        })
    return usuarios