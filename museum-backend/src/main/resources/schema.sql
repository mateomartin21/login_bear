create table if not exists exhibitions (
    id varchar(36) primary key,
    title varchar(100) not null,
    artwork_ids varchar(500) not null
);

create table if not exists artworks (
    id integer primary key,
    title varchar(150) not null,
    artist varchar(150) not null,
    period varchar(60) not null,
    image_url varchar(500) not null,
    source_url varchar(500),
    category varchar(40) not null,
    observation varchar(500) not null,
    image_asset varchar(200)
);
