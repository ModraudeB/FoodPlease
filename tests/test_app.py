import json
import sys
import os

# Ensure project root is on sys.path so `app` can be imported when running pytest from tests/
sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))
from app import app


def get_token(client):
    resp = client.post('/auth/login', json={'username': 'admin', 'password': 'password'})
    assert resp.status_code == 200
    data = resp.get_json()
    return data['access_token']


def test_login_and_protected_routes():
    client = app.test_client()
    token = get_token(client)
    # acceder lista
    resp = client.get('/comidas', headers={'Authorization': f'Bearer {token}'})
    assert resp.status_code == 200
    # crear item
    new_item = {'name': 'Hamburguesa', 'price': 5.5}
    resp = client.post('/comidas', json=new_item, headers={'Authorization': f'Bearer {token}'})
    assert resp.status_code == 201
    item = resp.get_json()
    assert item['name'] == 'Hamburguesa'
    item_id = item['id']
    # obtener detalle
    resp = client.get(f'/comidas/{item_id}', headers={'Authorization': f'Bearer {token}'})
    assert resp.status_code == 200
    # actualizar
    resp = client.put(f'/comidas/{item_id}', json={'price': 6.0}, headers={'Authorization': f'Bearer {token}'})
    assert resp.status_code == 200
    data = resp.get_json()
    assert data['price'] == 6.0
    # eliminar
    resp = client.delete(f'/comidas/{item_id}', headers={'Authorization': f'Bearer {token}'})
    assert resp.status_code == 200
