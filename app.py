from flask import Flask, request, jsonify
from flask_jwt_extended import (
    JWTManager,
    jwt_required,
    create_access_token,
    get_jwt_identity,
    create_refresh_token,  # añadido
)
from flask_cors import CORS
from flask_swagger_ui import get_swaggerui_blueprint
import os
from datetime import timedelta  # añadido


app = Flask(__name__)
# En producción, define JWT_SECRET_KEY como variable de entorno
app.config['JWT_SECRET_KEY'] = os.environ.get('JWT_SECRET_KEY', 'change-this-secret')
# Configurar expiración de tokens
app.config['JWT_ACCESS_TOKEN_EXPIRES'] = timedelta(minutes=15)
app.config['JWT_REFRESH_TOKEN_EXPIRES'] = timedelta(days=7)

jwt = JWTManager(app)
CORS(app)  # permitir peticiones desde la app Flutter o cualquier cliente; ajustar orígenes en producción

# Almacenamiento en memoria (demostración). Reemplazar por una base de datos en producción.
fast_food = []
id_counter = 1


@app.route('/auth/login', methods=['POST'])
def login():
    """Login demo. Body: {"username": "...", "password": "...}
    Responde con: {"access_token": "...", "refresh_token": "..."
    Credenciales demo: admin / password
    """
    data = request.get_json() or {}
    username = data.get('username')
    password = data.get('password')

    if username == 'admin' and password == 'password':
        token = create_access_token(identity=username)
        refresh = create_refresh_token(identity=username)
        return jsonify(access_token=token, refresh_token=refresh), 200

    return jsonify({"msg": "Usuario o contraseña inválidos"}), 401


@app.route('/comidas', methods=['GET'])
@jwt_required()
def list_comidas():
    """Lista todas las comidas rápidas"""
    return jsonify(fast_food), 200


@app.route('/comidas/<int:item_id>', methods=['GET'])
@jwt_required()
def get_comida(item_id):
    item = next((c for c in fast_food if c['id'] == item_id), None)
    if not item:
        return jsonify({"msg": "Comida no encontrada"}), 404
    return jsonify(item), 200


@app.route('/comidas', methods=['POST'])
@jwt_required()
def create_comida():
    """Crear una comida rápida. Body JSON: name (req), price (req), description, category"""
    data = request.get_json() or {}
    if 'name' not in data or 'price' not in data:
        return jsonify({"msg": "Faltan campos requeridos: name y price"}), 400

    global id_counter
    try:
        price = float(data.get('price'))
    except (TypeError, ValueError):
        return jsonify({"msg": "Precio inválido"}), 400

    item = {
        'id': id_counter,
        'name': data.get('name'),
        'description': data.get('description', ''),
        'price': price,
        'category': data.get('category', 'general'),
        'created_by': get_jwt_identity(),
    }
    fast_food.append(item)
    id_counter += 1
    return jsonify(item), 201


@app.route('/comidas/<int:item_id>', methods=['PUT'])
@jwt_required()
def update_comida(item_id):
    data = request.get_json() or {}
    item = next((c for c in fast_food if c['id'] == item_id), None)
    if not item:
        return jsonify({"msg": "Comida no encontrada"}), 404

    for key in ('name', 'description', 'price', 'category'):
        if key in data:
            if key == 'price':
                try:
                    item['price'] = float(data['price'])
                except (TypeError, ValueError):
                    return jsonify({"msg": "Precio inválido"}), 400
            else:
                item[key] = data[key]

    return jsonify(item), 200


@app.route('/comidas/<int:item_id>', methods=['DELETE'])
@jwt_required()
def delete_comida(item_id):
    global fast_food
    before = len(fast_food)
    fast_food = [c for c in fast_food if c['id'] != item_id]
    if len(fast_food) == before:
        return jsonify({"msg": "Comida no encontrada"}), 404
    return jsonify({"msg": "Comida eliminada"}), 200


@app.route('/auth/refresh', methods=['POST'])
@jwt_required(refresh=True)
def refresh_access_token():
    """Usar el refresh token (en Authorization: Bearer <refresh>) para obtener un nuevo access token."""
    identity = get_jwt_identity()
    new_access = create_access_token(identity=identity)
    return jsonify(access_token=new_access), 200


# NOTE: moved app.run to the bottom so all routes (including swagger) are registered


# ------------------------
# Swagger / OpenAPI setup
# ------------------------
openapi_spec = {
    "openapi": "3.0.0",
    "info": {
        "title": "FoodPlease API",
        "version": "1.0.0",
        "description": "CRUD de comida rápida con autenticación Bearer (JWT)"
    },
    "paths": {
        "/auth/login": {
            "post": {
                "summary": "Login",
                "requestBody": {
                    "required": True,
                    "content": {
                        "application/json": {
                            "schema": {"type": "object", "properties": {"username": {"type": "string"}, "password": {"type": "string"}}}
                        }
                    }
                },
                "responses": {
                    "200": {
                        "description": "Tokens de acceso y refresh",
                        "content": {
                            "application/json": {
                                "schema": {
                                    "type": "object",
                                    "properties": {
                                        "access_token": {"type": "string"},
                                        "refresh_token": {"type": "string"}
                                    }
                                }
                            }
                        }
                    },
                    "401": {"description": "Unauthorized"}
                }
            }
        },
        "/auth/refresh": {
            "post": {
                "summary": "Obtener nuevo access token usando el refresh token",
                "security": [{"bearerAuth": []}],
                "responses": {
                    "200": {
                        "description": "Nuevo access token",
                        "content": {
                            "application/json": {
                                "schema": {
                                    "type": "object",
                                    "properties": {"access_token": {"type": "string"}}
                                }
                            }
                        }
                    },
                    "401": {"description": "Refresh token inválido o expirado"}
                }
            }
        },
        "/comidas": {
            "get": {
                "summary": "Listar comidas",
                "security": [{"bearerAuth": []}],
                "responses": {"200": {"description": "Lista de comidas"}}
            },
            "post": {
                "summary": "Crear comida",
                "security": [{"bearerAuth": []}],
                "requestBody": {
                    "required": True,
                    "content": {
                        "application/json": {"schema": {"$ref": "#/components/schemas/ComidaCreate"}}
                    }
                },
                "responses": {"201": {"description": "Creada"}, "400": {"description": "Bad request"}}
            }
        },
        "/comidas/{item_id}": {
            "parameters": [{"name": "item_id", "in": "path", "required": True, "schema": {"type": "integer"}}],
            "get": {"summary": "Obtener comida", "security": [{"bearerAuth": []}], "responses": {"200": {"description": "OK"}, "404": {"description": "Not found"}}},
            "put": {"summary": "Actualizar comida", "security": [{"bearerAuth": []}], "requestBody": {"content": {"application/json": {"schema": {"$ref": "#/components/schemas/ComidaUpdate"}}}}, "responses": {"200": {"description": "Actualizada"}, "400": {"description": "Bad request"}}},
            "delete": {"summary": "Eliminar comida", "security": [{"bearerAuth": []}], "responses": {"200": {"description": "Eliminada"}, "404": {"description": "Not found"}}}
        }
    },
    "components": {
        "securitySchemes": {"bearerAuth": {"type": "http", "scheme": "bearer", "bearerFormat": "JWT"}},
        "schemas": {
            "Comida": {"type": "object", "properties": {"id": {"type": "integer"}, "name": {"type": "string"}, "description": {"type": "string"}, "price": {"type": "number"}, "category": {"type": "string"}}},
            "ComidaCreate": {"type": "object", "required": ["name", "price"], "properties": {"name": {"type": "string"}, "price": {"type": "number"}, "description": {"type": "string"}, "category": {"type": "string"}}},
            "ComidaUpdate": {"type": "object", "properties": {"name": {"type": "string"}, "price": {"type": "number"}, "description": {"type": "string"}, "category": {"type": "string"}}}
        }
    }
}


@app.route('/swagger.json')
def swagger_json():
    return jsonify(openapi_spec)


# Mount Swagger UI at /docs
SWAGGER_URL = '/docs'
API_URL = '/swagger.json'
swaggerui_blueprint = get_swaggerui_blueprint(SWAGGER_URL, API_URL, config={'app_name': "FoodPlease API"})
app.register_blueprint(swaggerui_blueprint, url_prefix=SWAGGER_URL)


if __name__ == '__main__':
    # Ejecutar: python app.py
    app.run(host='127.0.0.1', port=5000, debug=True)