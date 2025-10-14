# main.py — FastAPI + SQL Server (SP) con credenciales inline
import pyodbc
from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

# ====== CONFIGURACIÓN (ajusta estos valores) =======================
DB_SERVER    = "localhost,1433"     # ej: "localhost,1433" o "MIHOST\\SQLEXPRESS"
DB_NAMEBD    = "Tarea 2 BD1"
DB_USER      = "admin"
DB_PASSWORD  = "admin"
ODBC_DRIVER  = "ODBC Driver 17 for SQL Server"   # si usas 18, ver nota abajo
API_CORS_ORIGINS = ["http://localhost:5173"]     # Vite
# ===================================================================

def get_db_connection():
    connection_string = (
        f'DRIVER={{ODBC Driver 17 for SQL Server}};'
        f'SERVER={DB_SERVER};'
        f'DATABASE={DB_NAMEBD};'
        f'UID={DB_USER};'
        f'PWD={DB_PASSWORD}'
    )
    return pyodbc.connect(connection_string)

app = FastAPI(title="API Vacaciones")

# CORS para permitir llamadas desde tu Vite
app.add_middleware(
    CORSMiddleware,
    allow_origins=API_CORS_ORIGINS,
    allow_methods=["*"],
    allow_headers=["*"],
    allow_credentials=True,
)

@app.get("/")
def health():
    return {"ok": True, "service": "API R"}

# ======================= PARAMETROS =======================
class LoginIn(BaseModel):
    username: str
    password: str

class EmpleadoIn(BaseModel):
    valorDocumentoIdentidad: str
    nombre: str
    idPuesto: int
    fechaContratacion: str  # 'YYYY-MM-DD'

class MovimientoIn(BaseModel):
    idTipoMovimiento: int
    monto: float
    username: str  # quien postea

class Request(BaseModel):
    idEmpleado: int
    fechaInicio: str  # 'YYYY-MM-DD'
    fechaFin: str    # 'YYYY-MM-DD'
    username: str    # quien postea

# ===================== ENDPOINTS =======================

@app.post("/login")
async def login(body: LoginIn):
    try:
        conexion = get_db_connection()
        ejecutar = conexion.cursor()
        ip = "127.0.0.1"  # o usa request.client.host si quieres hacerlo dinámico

        sql = """
        DECLARE @uid INT, @rc INT, @tiempo INT;
        EXEC dbo.SP_Login
            @Username = ?, @Password = ?, @IP = ?,
            @UserId = @uid OUTPUT, @CodigoError = @rc OUTPUT, @TiempoRestante = @tiempo OUTPUT;
        SELECT @uid AS uid, @rc AS rc, @tiempo AS tiempo;
        """
        ejecutar.execute(sql, (body.username, body.password, ip))
        row = ejecutar.fetchone()

        if not row:
            raise HTTPException(status_code=500, detail="Sin respuesta de SP_Login")

        uid, rc, tiempo = row.uid, row.rc, row.tiempo
        conexion.commit()

        mensajes = {
            0: "Login exitoso",
            50001: "Usuario no existe",
            50002: "Contraseña incorrecta",
            50003: f"(“Demasiados intentos de login, intente de nuevo dentro de {tiempo} minutos",
            50008: "Error interno en la base de datos",
        }
        mensaje = mensajes.get(rc, f"Error desconocido ({rc})")

        if rc != 0:
            raise HTTPException(status_code=400, detail=mensaje)

        return {"success": True, "message": mensaje, "userId": uid}



    except HTTPException:
        raise
    except Exception as error:
        print(f'Error logear: {error}')
        raise HTTPException(status_code=500, detail='Error interno del servidor')
    finally:
        if 'ejecutar' in locals():
            ejecutar.close()
        if 'conexion' in locals():
            conexion.close()

