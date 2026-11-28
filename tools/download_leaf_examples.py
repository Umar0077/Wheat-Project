import pathlib,urllib.request
urls={27:'312002fdff1f0008.jpg',32:'0404187ffff03020.jpg',44:'cfcfc7c7c7c7c747.jpg',46:'fffe0000f00000ff.jpg'}
for number,name in urls.items():
 urllib.request.urlretrieve('https://wfd.sysbio.ru/media/large/leaf_rust/'+name,f'artifacts/samples/WFD_leaf_rust_{number}.jpg')
